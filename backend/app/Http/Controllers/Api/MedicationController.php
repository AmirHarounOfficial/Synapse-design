<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\MedicationResource;
use App\Models\Document;
use App\Models\Medication;
use App\Models\Student;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

/**
 * School medications, Jordan rules (no physician role):
 *  1. the parent authorises the medication and attaches the doctor's prescription;
 *  2. the nurse checks the prescription and approves it;
 *  3. only then can a dose be recorded as given (DoseAdministrationController).
 * Either side can create the request; the other side completes it.
 */
class MedicationController extends Controller
{
    /// GET /api/medications?status=&student_id=&awaiting=parent|nurse
    public function index(Request $request)
    {
        $query = Access::scope(Medication::query(), $request->user())->with('doses');

        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->filled('awaiting')) {
            $query->where('status', 'pending')->when(
                $request->string('awaiting')->toString() === 'parent',
                fn ($q) => $q->whereNull('parent_authorized_at'),
                fn ($q) => $q->whereNotNull('parent_authorized_at'),
            );
        }

        return MedicationResource::collection($query->orderBy('name')->paginate(50));
    }

    /// GET /api/students/{student}/medications
    public function forStudent(Request $request, Student $student)
    {
        Access::student($request->user(), $student);

        return MedicationResource::collection(
            $student->medications()->with('doses')->orderBy('name')->get()
        );
    }

    public function show(Request $request, Medication $medication)
    {
        Access::student($request->user(), $medication->student_id);

        return new MedicationResource($medication->load(['doses', 'administrations', 'prescription']));
    }

    private function fields(bool $creating): array
    {
        $req = $creating ? 'required' : 'sometimes';

        return [
            'name' => [$req, 'string', 'max:255'],
            'name_ar' => ['nullable', 'string', 'max:255'],
            'dosage' => [$req, 'string', 'max:255'],
            'route' => ['nullable', 'string', 'max:64'],
            'instructions' => ['nullable', 'string'],
            'prescribed_by' => ['nullable', 'string', 'max:255'],
            'supply_count' => ['nullable', 'integer', 'min:0'],
            'low_supply_threshold' => ['nullable', 'integer', 'min:0'],
            'start_date' => ['nullable', 'date'],
            'end_date' => ['nullable', 'date', 'after_or_equal:start_date'],
            'prescription_document_id' => ['nullable', 'integer', 'exists:documents,id'],
            'doses' => ['sometimes', 'array'],
            'doses.*.scheduled_time' => ['required_with:doses', 'date_format:H:i'],
            'doses.*.label' => ['nullable', 'string', 'max:64'],
            'doses.*.days_of_week' => ['nullable', 'array'],
        ];
    }

    private function checkPrescription(?int $documentId, int $studentId): void
    {
        if ($documentId !== null && ! Document::whereKey($documentId)->where('student_id', $studentId)->exists()) {
            throw ValidationException::withMessages([
                'prescription_document_id' => 'The prescription must be a document of this student.',
            ]);
        }
    }

    /**
     * POST /api/medications — nurse or parent asks for a school medication.
     * A parent's request counts as their authorisation; a nurse's request waits for the parent.
     */
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate(['student_id' => ['required', 'integer']] + $this->fields(true));
        $student = Access::student($user, $data['student_id']);
        if ($user->isParent()) {
            abort_unless(Access::isGuardian($user, $student), 403);
        }
        $this->checkPrescription($data['prescription_document_id'] ?? null, $student->id);

        $doses = $data['doses'] ?? [];
        unset($data['doses']);
        $medication = Medication::create($data + [
            'status' => 'pending',
            'created_by' => $user->id,
            'requires_physician' => false,
            'parent_authorized_by' => $user->isParent() ? $user->id : null,
            'parent_authorized_at' => $user->isParent() ? now() : null,
        ]);
        foreach ($doses as $dose) {
            $medication->doses()->create($dose);
        }
        Audit::record($user, 'medication.requested', $medication);

        if ($user->isParent()) {
            Notify::send(Access::nurses($student->school_id), 'medication_authorized',
                ['Medication to check', "{$user->name} authorised {$medication->name} for {$student->name}. Please check the prescription."],
                ['دواء بانتظار المراجعة', "وافق {$user->name} على {$medication->name} للطالب {$student->name}. يرجى مراجعة الوصفة الطبية."],
                ['medication_id' => $medication->id, 'student_id' => $student->id]);
        } else {
            Notify::send(Access::guardians($student), 'medication_authorization_needed',
                ['Medication needs your approval', "The school nurse added {$medication->name} for {$student->name}. Please approve it and attach the prescription."],
                ['دواء بانتظار موافقتك', "أضافت ممرضة المدرسة {$medication->name} لـ {$student->name}. يرجى الموافقة عليه وإرفاق الوصفة الطبية."],
                ['medication_id' => $medication->id, 'student_id' => $student->id]);
        }

        return (new MedicationResource($medication->load('doses')))->response()->setStatusCode(201);
    }

    /// PUT/PATCH /api/medications/{medication} — nurse edits details; a change after approval needs the parent again.
    public function update(Request $request, Medication $medication)
    {
        Access::student($request->user(), $medication->student_id);
        $data = $request->validate($this->fields(false));
        $this->checkPrescription($data['prescription_document_id'] ?? null, $medication->student_id);
        $doses = $data['doses'] ?? null;
        unset($data['doses']);

        $changesTreatment = collect(['name', 'dosage', 'route', 'instructions'])
            ->contains(fn ($f) => array_key_exists($f, $data) && $data[$f] !== $medication->{$f});
        if ($changesTreatment && $medication->status !== 'declined') {
            $data += ['status' => 'pending', 'parent_authorized_by' => null, 'parent_authorized_at' => null,
                'approved_by' => null, 'approved_at' => null];
        }
        $medication->update($data);
        if ($doses !== null) {
            $medication->doses()->delete();
            foreach ($doses as $dose) {
                $medication->doses()->create($dose);
            }
        }
        Audit::record($request->user(), 'medication.updated', $medication, ['reauthorization' => $changesTreatment]);

        if ($changesTreatment) {
            $student = $medication->student;
            Notify::send(Access::guardians($student), 'medication_authorization_needed',
                ['Medication changed', "{$medication->name} for {$student->name} was changed. Please approve it again."],
                ['تعديل على دواء', "تم تعديل {$medication->name} لـ {$student->name}. يرجى الموافقة عليه مجدداً."],
                ['medication_id' => $medication->id, 'student_id' => $student->id]);
        }

        return new MedicationResource($medication->load('doses'));
    }

    /// POST /api/medications/{medication}/authorize {prescription_document_id?} — parent.
    public function authorizeByParent(Request $request, Medication $medication)
    {
        $user = $request->user();
        abort_unless(Access::isGuardian($user, $medication->student_id), 404);
        abort_unless($medication->status === 'pending', 409, 'This medication is not waiting for your approval.');
        $data = $request->validate(['prescription_document_id' => ['nullable', 'integer', 'exists:documents,id']]);
        $this->checkPrescription($data['prescription_document_id'] ?? null, $medication->student_id);

        $medication->update([
            'parent_authorized_by' => $user->id,
            'parent_authorized_at' => now(),
            'prescription_document_id' => $data['prescription_document_id'] ?? $medication->prescription_document_id,
        ]);
        Audit::record($user, 'medication.parent_authorized', $medication);
        $student = $medication->student;
        Notify::send(Access::nurses($student->school_id), 'medication_authorized',
            ['Medication to check', "{$user->name} approved {$medication->name} for {$student->name}. Please check the prescription."],
            ['دواء بانتظار المراجعة', "وافق {$user->name} على {$medication->name} للطالب {$student->name}. يرجى مراجعة الوصفة الطبية."],
            ['medication_id' => $medication->id, 'student_id' => $student->id]);

        return new MedicationResource($medication);
    }

    /// POST /api/medications/{medication}/approve — nurse, after checking the parent's authorisation and prescription.
    public function approve(Request $request, Medication $medication)
    {
        Access::student($request->user(), $medication->student_id);
        abort_unless($medication->status === 'pending', 409, 'This medication is not waiting for approval.');
        if ($medication->parent_authorized_at === null) {
            throw ValidationException::withMessages(['medication' => 'The parent has not approved this medication yet.']);
        }
        if ($medication->prescription_document_id === null) {
            throw ValidationException::withMessages(['prescription_document_id' => 'Attach the doctor\'s prescription before approving.']);
        }

        $medication->update(['status' => 'approved', 'approved_by' => $request->user()->id, 'approved_at' => now()]);
        Audit::record($request->user(), 'medication.approved', $medication);
        $student = $medication->student;
        Notify::send(Access::guardians($student), 'medication_approved',
            ['Medication approved', "The school nurse approved {$medication->name} for {$student->name}."],
            ['تمت الموافقة على الدواء', "وافقت ممرضة المدرسة على {$medication->name} لـ {$student->name}."],
            ['medication_id' => $medication->id, 'student_id' => $student->id]);

        return new MedicationResource($medication);
    }

    /// POST /api/medications/{medication}/decline {reason} — nurse (prescription missing or unsafe) or parent (refuses).
    public function decline(Request $request, Medication $medication)
    {
        $user = $request->user();
        Access::student($user, $medication->student_id);
        if ($user->isParent()) {
            abort_unless(Access::isGuardian($user, $medication->student_id), 404);
        }
        abort_unless($medication->status === 'pending', 409, 'This medication is not waiting for a decision.');
        $data = $request->validate(['reason' => ['required', 'string', 'max:255']]);

        $medication->update([
            'status' => 'declined',
            'declined_reason' => $data['reason'],
            'approved_by' => $user->isNurse() ? $user->id : $medication->approved_by,
            'approved_at' => $user->isNurse() ? now() : $medication->approved_at,
        ]);
        Audit::record($user, 'medication.declined', $medication, ['reason' => $data['reason']]);
        $student = $medication->student;
        $to = $user->isNurse() ? Access::guardians($student) : Access::nurses($student->school_id);
        Notify::send($to, 'medication_declined',
            ['Medication declined', "{$medication->name} for {$student->name} was declined: {$data['reason']}"],
            ['تم رفض الدواء', "تم رفض {$medication->name} لـ {$student->name}: {$data['reason']}"],
            ['medication_id' => $medication->id, 'student_id' => $student->id], $user);

        return new MedicationResource($medication);
    }

    /// POST /api/medications/{medication}/suspend {reason} — parent pauses, or nurse stops, a school dose.
    public function suspend(Request $request, Medication $medication)
    {
        $user = $request->user();
        Access::student($user, $medication->student_id);
        abort_unless(in_array($medication->status, ['approved', 'active', 'pending'], true), 409, 'This medication cannot be paused.');
        $data = $request->validate(['reason' => ['required', 'string', 'max:255']]);

        $medication->update([
            'status' => 'suspended',
            'suspended_by' => $user->id,
            'suspended_at' => now(),
            'suspended_reason' => $data['reason'],
        ]);
        Audit::record($user, 'medication.suspended', $medication, ['reason' => $data['reason']]);
        $student = $medication->student;
        $to = $user->isNurse() ? Access::guardians($student) : Access::nurses($student->school_id);
        Notify::send($to, 'medication_suspended',
            ['Medication paused', "{$medication->name} for {$student->name} is paused: {$data['reason']}"],
            ['تم إيقاف الدواء مؤقتاً', "تم إيقاف {$medication->name} لـ {$student->name} مؤقتاً: {$data['reason']}"],
            ['medication_id' => $medication->id, 'student_id' => $student->id], $user);

        return new MedicationResource($medication);
    }

    /// POST /api/medications/{medication}/resume — a parent's pause is lifted only by a parent.
    public function resume(Request $request, Medication $medication)
    {
        $user = $request->user();
        Access::student($user, $medication->student_id);
        abort_unless($medication->status === 'suspended', 409, 'This medication is not paused.');
        $pausedByParent = $medication->suspended_by !== null
            && $medication->student->guardians()->whereKey($medication->suspended_by)->exists();
        abort_if($pausedByParent && ! $user->isParent(), 403, 'The parent paused this medication; only the parent can resume it.');

        $medication->update([
            'status' => $medication->approved_at !== null && $medication->parent_authorized_at !== null ? 'approved' : 'pending',
            'suspended_by' => null, 'suspended_at' => null, 'suspended_reason' => null,
        ]);
        Audit::record($user, 'medication.resumed', $medication);
        $student = $medication->student;
        $to = $user->isNurse() ? Access::guardians($student) : Access::nurses($student->school_id);
        Notify::send($to, 'medication_resumed',
            ['Medication resumed', "{$medication->name} for {$student->name} is resumed."],
            ['استئناف الدواء', "تم استئناف {$medication->name} لـ {$student->name}."],
            ['medication_id' => $medication->id, 'student_id' => $student->id], $user);

        return new MedicationResource($medication);
    }

    /// POST /api/medications/{medication}/notify-low-supply — nurse asks the parents for a refill.
    public function notifyLowSupply(Request $request, Medication $medication)
    {
        Access::student($request->user(), $medication->student_id);
        $student = $medication->student;
        Notify::send(Access::guardians($student), 'medication_low_supply',
            ['Medication running low', "Please send more {$medication->name} for {$student->name}. Remaining: ".($medication->supply_count ?? '?')],
            ['الدواء على وشك النفاد', "يرجى إرسال كمية إضافية من {$medication->name} لـ {$student->name}. المتبقي: ".($medication->supply_count ?? '?')],
            ['medication_id' => $medication->id, 'student_id' => $student->id]);
        Audit::record($request->user(), 'medication.low_supply_notified', $medication);

        return response()->json(['message' => 'Parents notified.']);
    }
}
