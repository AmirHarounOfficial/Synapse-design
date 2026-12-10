<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\EmergencyConsentResource;
use App\Models\ClinicVisit;
use App\Models\EmergencyConsent;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * Emergency consent: the nurse asks the parents for permission (for example to
 * take the child to hospital); a parent answers. If nobody answers, the nurse
 * calls 911 — the app never blocks emergency care.
 */
class EmergencyConsentController extends Controller
{
    /// GET /api/emergency-consents?status=&student_id=
    public function index(Request $request)
    {
        $query = Access::scope(EmergencyConsent::query(), $request->user())->with('student');

        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }

        return EmergencyConsentResource::collection($query->latest()->paginate(50));
    }

    public function show(Request $request, EmergencyConsent $emergencyConsent)
    {
        Access::student($request->user(), $emergencyConsent->student_id);

        return new EmergencyConsentResource($emergencyConsent->load('student'));
    }

    /// POST /api/emergency-consents {student_id, clinic_visit_id?, details} — nurse.
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'clinic_visit_id' => ['nullable', 'integer', 'exists:clinic_visits,id'],
            'details' => ['required', 'string', 'max:2000'],
        ]);
        $student = Access::student($user, $data['student_id']);
        if (isset($data['clinic_visit_id'])) {
            abort_unless(ClinicVisit::whereKey($data['clinic_visit_id'])->where('student_id', $student->id)->exists(), 422,
                'The clinic visit belongs to another student.');
        }

        $consent = EmergencyConsent::create($data + ['requested_by' => $user->id, 'status' => 'pending']);
        Audit::record($user, 'emergency_consent.requested', $consent);
        Notify::send(Access::guardians($student), 'emergency_consent',
            ['Urgent: your approval is needed', "The school nurse needs your approval for {$student->name}: {$consent->details}"],
            ['عاجل: مطلوب موافقتك', "تحتاج ممرضة المدرسة إلى موافقتك بخصوص {$student->name}: {$consent->details}"],
            ['emergency_consent_id' => $consent->id, 'student_id' => $student->id]);

        return (new EmergencyConsentResource($consent->load('student')))->response()->setStatusCode(201);
    }

    /// POST /api/emergency-consents/{emergency_consent}/respond {status: approved|declined} — a parent of the child.
    public function respond(Request $request, EmergencyConsent $emergencyConsent)
    {
        $user = $request->user();
        abort_unless(Access::isGuardian($user, $emergencyConsent->student_id), 404);
        abort_unless($emergencyConsent->status === 'pending', 409, 'This request was already answered.');
        $data = $request->validate(['status' => ['required', 'in:approved,declined']]);

        $emergencyConsent->update([
            'status' => $data['status'],
            'parent_id' => $user->id,
            'responded_at' => now(),
        ]);
        Audit::record($user, 'emergency_consent.'.$data['status'], $emergencyConsent);
        $student = $emergencyConsent->student;
        $approved = $data['status'] === 'approved';
        Notify::send(Access::nurses($student->school_id), 'emergency_consent_answered',
            [$approved ? 'Parent approved' : 'Parent declined', "{$user->name} ".($approved ? 'approved' : 'declined')." the emergency request for {$student->name}."],
            [$approved ? 'وافق ولي الأمر' : 'رفض ولي الأمر', ($approved ? 'وافق ' : 'رفض ')."{$user->name} على الطلب الطارئ بخصوص {$student->name}."],
            ['emergency_consent_id' => $emergencyConsent->id, 'student_id' => $student->id]);
        Notify::send(Access::guardians($student), 'emergency_consent_answered',
            ['Emergency request answered', "{$user->name} answered the school's emergency request for {$student->name}."],
            ['تمت الإجابة على الطلب الطارئ', "أجاب {$user->name} على الطلب الطارئ من المدرسة بخصوص {$student->name}."],
            ['emergency_consent_id' => $emergencyConsent->id, 'student_id' => $student->id], $user);

        return new EmergencyConsentResource($emergencyConsent->load('student'));
    }
}
