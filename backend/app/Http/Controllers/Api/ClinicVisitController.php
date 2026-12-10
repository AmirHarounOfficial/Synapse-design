<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ClinicVisitResource;
use App\Models\ClinicVisit;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/** Clinic visits: the nurse records them; parents see their own children's. */
class ClinicVisitController extends Controller
{
    /// GET /api/clinic-visits?date=&student_id=&emergency=1
    public function index(Request $request)
    {
        $query = Access::scope(ClinicVisit::query(), $request->user())->with('student');

        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->filled('date')) {
            $query->whereDate('visited_at', $request->string('date'));
        }
        if ($request->boolean('emergency')) {
            $query->where('is_emergency', true);
        }

        return ClinicVisitResource::collection($query->orderByDesc('visited_at')->paginate(50));
    }

    public function show(Request $request, ClinicVisit $clinicVisit)
    {
        Access::student($request->user(), $clinicVisit->student_id);

        return new ClinicVisitResource($clinicVisit->load('student'));
    }

    private function rules(bool $creating): array
    {
        return [
            'reason' => [$creating ? 'required' : 'sometimes', 'string', 'max:255'],
            'reason_ar' => ['nullable', 'string', 'max:255'],
            'notes' => ['nullable', 'string'],
            'severity' => ['nullable', 'in:low,medium,high,critical'],
            'is_emergency' => ['boolean'],
            'visited_at' => ['nullable', 'date'],
            // returned_to_class | sent_home | referred_to_hospital | ambulance_called | resting
            'outcome' => ['nullable', 'string', 'max:64'],
            'photo_url' => ['nullable', 'string', 'max:2048'],
        ];
    }

    /// POST /api/clinic-visits — nurse. The parents are told about every visit.
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate(['student_id' => ['required', 'integer']] + $this->rules(true));
        $student = Access::student($user, $data['student_id']);

        $visit = ClinicVisit::create($data + [
            'school_id' => $student->school_id,
            'nurse_id' => $user->id,
            'visited_at' => $data['visited_at'] ?? now(),
        ]);
        Audit::record($user, 'clinic_visit.created', $visit);

        $urgent = $visit->is_emergency || in_array($visit->severity, ['high', 'critical'], true);
        Notify::send(Access::guardians($student), $urgent ? 'clinic_emergency' : 'clinic_visit',
            [$urgent ? 'Urgent: clinic visit' : 'Clinic visit', "{$student->name} visited the school clinic: {$visit->reason}."],
            [$urgent ? 'عاجل: زيارة العيادة' : 'زيارة العيادة', "زار {$student->name} عيادة المدرسة: ".($visit->reason_ar ?: $visit->reason).'.'],
            ['clinic_visit_id' => $visit->id, 'student_id' => $student->id]);

        return (new ClinicVisitResource($visit->load('student')))->response()->setStatusCode(201);
    }

    public function update(Request $request, ClinicVisit $clinicVisit)
    {
        Access::student($request->user(), $clinicVisit->student_id);
        $clinicVisit->update($request->validate($this->rules(false)));
        Audit::record($request->user(), 'clinic_visit.updated', $clinicVisit);

        return new ClinicVisitResource($clinicVisit->load('student'));
    }
}
