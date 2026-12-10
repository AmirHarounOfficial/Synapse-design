<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\DoseAdministrationResource;
use App\Models\DoseAdministration;
use App\Models\Medication;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class DoseAdministrationController extends Controller
{
    /// GET /api/dose-administrations?date=&student_id=&medication_id=
    public function index(Request $request)
    {
        $query = Access::scope(DoseAdministration::query(), $request->user());

        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->filled('medication_id')) {
            $query->where('medication_id', $request->integer('medication_id'));
        }
        if ($request->filled('date')) {
            $date = $request->string('date');
            $query->where(fn ($w) => $w
                ->whereDate('administered_at', $date)
                ->orWhereDate('scheduled_for', $date));
        }

        return DoseAdministrationResource::collection(
            $query->orderByDesc('administered_at')->paginate(50)
        );
    }

    /**
     * POST /api/dose-administrations — the nurse records a dose.
     * A dose can be recorded as given only when the parent authorised the
     * medication and the nurse approved it. The parent is told every time.
     */
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'medication_id' => ['required', 'integer', 'exists:medications,id'],
            'student_id' => ['nullable', 'integer'],
            'scheduled_for' => ['nullable', 'date'],
            'status' => ['required', 'in:given,missed,refused,conflict'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);
        $medication = Medication::findOrFail($data['medication_id']);
        $student = Access::student($user, $medication->student_id);
        if (isset($data['student_id']) && (int) $data['student_id'] !== $medication->student_id) {
            throw ValidationException::withMessages(['student_id' => 'This medication belongs to another student.']);
        }
        if ($data['status'] === 'given' && ! $medication->canBeGiven()) {
            throw ValidationException::withMessages([
                'medication_id' => $medication->parent_authorized_at === null
                    ? 'The parent has not approved this medication. It cannot be given.'
                    : 'This medication is not approved or is paused. It cannot be given.',
            ]);
        }

        $dose = DoseAdministration::create([
            'medication_id' => $medication->id,
            'student_id' => $student->id,
            'scheduled_for' => $data['scheduled_for'] ?? null,
            'status' => $data['status'],
            'notes' => $data['notes'] ?? null,
            'administered_by' => $user->id,
            'administered_at' => now(),
        ]);
        Audit::record($user, 'dose.'.$data['status'], $dose, ['medication_id' => $medication->id]);

        $time = now()->timezone(config('app.timezone'))->format('H:i');
        [$en, $ar] = match ($data['status']) {
            'given' => ["{$student->name} received {$medication->name} ({$medication->dosage}) at {$time}.",
                "تلقى {$student->name} دواء {$medication->name} ({$medication->dosage}) الساعة {$time}."],
            'refused' => ["{$student->name} refused {$medication->name} at {$time}.",
                "رفض {$student->name} تناول {$medication->name} الساعة {$time}."],
            'missed' => ["{$student->name} missed the {$medication->name} dose at {$time}.",
                "فات {$student->name} موعد جرعة {$medication->name} الساعة {$time}."],
            default => ["The {$medication->name} dose for {$student->name} was held back by the nurse.",
                "أوقفت الممرضة جرعة {$medication->name} لـ {$student->name}."],
        };
        Notify::send(Access::guardians($student), 'dose_'.$data['status'],
            ['School medication', $en], ['دواء المدرسة', $ar],
            ['medication_id' => $medication->id, 'student_id' => $student->id, 'dose_id' => $dose->id]);

        if ($data['status'] === 'given' && $medication->supply_count !== null) {
            $medication->decrement('supply_count');
            $medication->refresh();
            if ($medication->low_supply_threshold !== null && $medication->supply_count === $medication->low_supply_threshold) {
                Notify::send(Access::guardians($student), 'medication_low_supply',
                    ['Medication running low', "Please send more {$medication->name} for {$student->name}. Remaining: {$medication->supply_count}"],
                    ['الدواء على وشك النفاد', "يرجى إرسال كمية إضافية من {$medication->name} لـ {$student->name}. المتبقي: {$medication->supply_count}"],
                    ['medication_id' => $medication->id, 'student_id' => $student->id]);
            }
        }

        return (new DoseAdministrationResource($dose))->response()->setStatusCode(201);
    }
}
