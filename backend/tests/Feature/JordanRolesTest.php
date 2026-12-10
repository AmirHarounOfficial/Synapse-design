<?php

namespace Tests\Feature;

use App\Models\AppNotification;
use App\Models\AuditLog;
use App\Models\AuthorizedPerson;
use App\Models\BusRoute;
use App\Models\EmergencyConsent;
use App\Models\Medication;
use App\Models\Student;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * The three Jordan roles and every hand-off between them, on the demo data
 * (database/seeders/DatabaseSeeder.php): nurse Rania, parents Omar (Yousef,
 * Lina) and Sara (Kareem), drivers Khaled (route 1) and Ahmad (route 2).
 */
class JordanRolesTest extends TestCase
{
    use RefreshDatabase;

    protected $seed = true;

    private function as(string $email): User
    {
        $user = User::where('email', $email)->firstOrFail();
        Sanctum::actingAs($user);

        return $user;
    }

    private function student(string $name): Student
    {
        return Student::where('name', $name)->firstOrFail();
    }

    private function notified(User $user, string $type): bool
    {
        return AppNotification::where('user_id', $user->id)->where('type', $type)->exists();
    }

    private function nurse(): User
    {
        return User::where('email', 'nurse@schookeep.jo')->first();
    }

    private function omar(): User
    {
        return User::where('email', 'parent@schookeep.jo')->first();
    }

    public function test_only_the_three_roles_exist_and_removed_features_are_gone(): void
    {
        $this->assertEqualsCanonicalizing(['nurse', 'parent', 'bus_driver'], User::distinct()->pluck('role')->map->value->all());
        $this->as('nurse@schookeep.jo');
        foreach (['cafeteria-alerts', 'meals', 'counselor-tags', 'permissions', 'sms-wallet', 'after-hours-requests'] as $removed) {
            $this->getJson("/api/$removed")->assertNotFound();
        }
    }

    public function test_a_parent_sees_only_their_own_children(): void
    {
        $this->as('parent2@schookeep.jo');
        $yousef = $this->student('Yousef Haddad');

        $this->getJson('/api/students')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.name', 'Kareem Nasser');
        $this->getJson("/api/students/{$yousef->id}")->assertNotFound();
        $this->getJson('/api/clinic-visits')->assertOk()->assertJsonMissing(['student_id' => $yousef->id]);
        $this->getJson("/api/clinic-visits?student_id={$yousef->id}")->assertJsonCount(0, 'data');
        $this->getJson("/api/medications?student_id={$yousef->id}")->assertJsonCount(0, 'data');
        $this->getJson("/api/students/{$yousef->id}/medications")->assertNotFound();
        $this->getJson("/api/dose-administrations?student_id={$this->student('Lina Haddad')->id}")->assertJsonCount(0, 'data');
        $this->getJson("/api/students/{$yousef->id}/authorized-persons")->assertNotFound();
        $this->getJson('/api/staff')->assertForbidden();
    }

    public function test_a_driver_sees_only_their_riders_without_health_details(): void
    {
        $this->as('bus@schookeep.jo');

        $names = collect($this->getJson('/api/students')->assertOk()->json('data'))->pluck('name')->sort()->values()->all();
        $this->assertSame(['Kareem Nasser', 'Lina Haddad', 'Maya Saleh', 'Yousef Haddad'], $names);
        $this->getJson("/api/students/{$this->student('Yousef Haddad')->id}")
            ->assertOk()->assertJsonMissingPath('data.medical_summary')->assertJsonMissingPath('data.national_id')
            ->assertJsonPath('data.allergens.0.allergen', 'Peanuts');
        $this->getJson("/api/students/{$this->student('Tamer Abbadi')->id}")->assertNotFound();
        $this->getJson('/api/clinic-visits')->assertForbidden();
        $this->getJson('/api/medications')->assertForbidden();
        $this->getJson('/api/bus-routes')->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_medication_needs_the_parent_and_the_prescription_before_any_dose(): void
    {
        Storage::fake('public');
        $kareem = $this->student('Kareem Nasser');
        $sara = User::where('email', 'parent2@schookeep.jo')->first();
        $ibuprofen = Medication::where('name', 'Ibuprofen')->first();

        // Waiting for the parent: the nurse can neither approve nor give it.
        $this->as('nurse@schookeep.jo');
        $this->getJson("/api/medications/{$ibuprofen->id}")->assertJsonPath('data.awaiting', 'parent');
        $this->postJson("/api/medications/{$ibuprofen->id}/approve")->assertUnprocessable();
        $this->postJson('/api/dose-administrations', ['medication_id' => $ibuprofen->id, 'status' => 'given'])->assertUnprocessable();

        // Another parent cannot authorise it; Kareem's mother can, with the prescription.
        $this->as('parent@schookeep.jo');
        $this->postJson("/api/medications/{$ibuprofen->id}/authorize")->assertNotFound();
        Sanctum::actingAs($sara);
        $doc = $this->post('/api/documents', [
            'file' => UploadedFile::fake()->create('rx.pdf', 20, 'application/pdf'),
            'student_id' => $kareem->id, 'type' => 'prescription',
        ], ['Accept' => 'application/json'])->assertCreated()->json('data.id');
        $this->assertTrue($this->notified($this->nurse(), 'document_review'));
        $this->postJson("/api/medications/{$ibuprofen->id}/authorize", ['prescription_document_id' => $doc])
            ->assertOk()->assertJsonPath('data.awaiting', 'nurse');
        $this->assertTrue($this->notified($this->nurse(), 'medication_authorized'));
        $this->postJson("/api/medications/{$ibuprofen->id}/approve")->assertForbidden();

        // The nurse approves; now a dose can be given and the parent is told.
        $this->as('nurse@schookeep.jo');
        $this->postJson("/api/medications/{$ibuprofen->id}/approve")->assertOk()->assertJsonPath('data.can_be_given', true);
        $this->assertTrue($this->notified($sara, 'medication_approved'));
        $this->postJson('/api/dose-administrations', ['medication_id' => $ibuprofen->id, 'status' => 'given'])->assertCreated();
        $this->assertTrue($this->notified($sara, 'dose_given'));

        // Changing the dose sends it back to the parent.
        $this->patchJson("/api/medications/{$ibuprofen->id}", ['dosage' => '400 mg'])
            ->assertOk()->assertJsonPath('data.status', 'pending')->assertJsonPath('data.awaiting', 'parent');
        $this->postJson('/api/dose-administrations', ['medication_id' => $ibuprofen->id, 'status' => 'given'])->assertUnprocessable();
    }

    public function test_a_parent_can_request_pause_and_resume_a_medication(): void
    {
        $lina = $this->student('Lina Haddad');
        $cetirizine = Medication::where('name', 'Cetirizine')->first();

        $this->as('parent@schookeep.jo');
        $id = $this->postJson('/api/medications', [
            'student_id' => $lina->id, 'name' => 'Paracetamol syrup', 'dosage' => '5 ml',
            'doses' => [['scheduled_time' => '10:30', 'label' => 'Break']],
        ])->assertCreated()->assertJsonPath('data.awaiting', 'nurse')->json('data.id');
        $this->assertTrue($this->notified($this->nurse(), 'medication_authorized'));
        $this->postJson('/api/medications', ['student_id' => $this->student('Kareem Nasser')->id, 'name' => 'X', 'dosage' => '1'])->assertNotFound();

        $this->postJson("/api/medications/{$cetirizine->id}/suspend", ['reason' => 'Doctor stopped it'])->assertOk()->assertJsonPath('data.status', 'suspended');
        $this->assertTrue($this->notified($this->nurse(), 'medication_suspended'));
        $this->as('nurse@schookeep.jo');
        $this->postJson('/api/dose-administrations', ['medication_id' => $cetirizine->id, 'status' => 'given'])->assertUnprocessable();
        $this->postJson("/api/medications/{$cetirizine->id}/resume")->assertForbidden();
        $this->as('parent@schookeep.jo');
        $this->postJson("/api/medications/{$cetirizine->id}/resume")->assertOk()->assertJsonPath('data.status', 'approved');

        $this->postJson('/api/home-dose-reports', [
            'student_id' => $lina->id, 'medication_id' => $cetirizine->id, 'given_at' => now()->subHour()->toIso8601String(),
        ])->assertCreated();
        $this->assertTrue($this->notified($this->nurse(), 'home_dose_reported'));
        $this->assertNotNull($id);
    }

    public function test_the_driver_hands_a_child_over_only_to_an_authorised_person(): void
    {
        $khaled = $this->as('bus@schookeep.jo');
        $route = BusRoute::where('driver_id', $khaled->id)->first();
        $yousef = $this->student('Yousef Haddad');

        $this->postJson("/api/bus-routes/{$route->id}/start")->assertOk()->assertJsonPath('data.status', 'in_progress');
        $this->assertTrue($this->notified($this->omar(), 'bus_started'));
        $this->postJson("/api/bus-routes/{$route->id}/events", ['student_id' => $yousef->id, 'type' => 'boarding', 'status' => 'boarded'])->assertCreated();
        $this->postJson("/api/bus-routes/{$route->id}/events", ['student_id' => $this->student('Tamer Abbadi')->id, 'type' => 'boarding', 'status' => 'boarded'])->assertUnprocessable();

        // A child on another route, an unknown code, a removed person: refused.
        $this->postJson('/api/pickups/scan', ['qr_token' => 'nope'])->assertNotFound()->assertJsonPath('status', 'denied');
        $grandmother = AuthorizedPerson::where('qr_token', 'SKJ-DEMO-YOUSEF-GRANDMOTHER')->first();
        $grandmother->update(['is_active' => false]);
        $this->postJson('/api/pickups/scan', ['qr_token' => $grandmother->qr_token])->assertNotFound();

        $pickup = $this->postJson('/api/pickups/scan', ['qr_token' => 'SKJ-DEMO-YOUSEF-FATHER', 'bus_route_id' => $route->id])
            ->assertCreated()->assertJsonPath('data.location', 'bus_stop')->assertJsonPath('data.stop_name', 'Khalda Circle')->json('data.id');
        $this->postJson("/api/pickups/$pickup/release")->assertOk()->assertJsonPath('data.status', 'released');
        $this->assertTrue($this->notified($this->omar(), 'pickup_released'));
        $this->assertDatabaseHas('bus_boarding_events', ['student_id' => $yousef->id, 'status' => 'deboarded']);

        // Nobody at Kareem's stop: the parent and the nurses are alerted.
        $this->postJson('/api/pickups/no-show', ['student_id' => $this->student('Kareem Nasser')->id])->assertCreated();
        $this->assertTrue($this->notified(User::where('email', 'parent2@schookeep.jo')->first(), 'pickup_no_show'));
        $this->assertTrue($this->notified($this->nurse(), 'pickup_no_show'));

        $this->as('bus2@schookeep.jo');
        $this->postJson('/api/pickups/scan', ['qr_token' => 'SKJ-DEMO-LINA-FATHER'])->assertNotFound();
        $this->postJson("/api/bus-routes/{$route->id}/start")->assertNotFound();
    }

    public function test_the_nurse_handles_the_gate_and_a_refused_pickup(): void
    {
        $this->as('nurse@schookeep.jo');
        $pickup = $this->postJson('/api/pickups/scan', ['qr_token' => 'SKJ-DEMO-KAREEM-MOTHER'])
            ->assertCreated()->assertJsonPath('data.location', 'gate')->json('data.id');
        $this->postJson("/api/pickups/$pickup/deny", ['reason' => 'Photo did not match'])->assertOk()->assertJsonPath('data.status', 'denied');
        $this->assertTrue($this->notified(User::where('email', 'parent2@schookeep.jo')->first(), 'pickup_denied'));
        $this->postJson("/api/pickups/$pickup/release")->assertStatus(409);
        $this->postJson('/api/pickups/manual', ['student_id' => $this->student('Lina Haddad')->id, 'collector_name' => 'Omar Haddad', 'relationship' => 'Father'])
            ->assertCreated()->assertJsonPath('data.status', 'released');

        $this->as('parent@schookeep.jo');
        $this->postJson('/api/pickups/scan', ['qr_token' => 'SKJ-DEMO-LINA-FATHER'])->assertForbidden();
    }

    public function test_parents_manage_who_may_collect_their_child(): void
    {
        $lina = $this->student('Lina Haddad');
        $this->as('parent@schookeep.jo');
        $this->postJson("/api/students/{$lina->id}/authorized-persons", ['name' => 'Uncle Sami', 'relationship' => 'Uncle', 'phone' => '0791234567'])
            ->assertCreated()->assertJsonPath('data.is_active', true)->assertJsonStructure(['data' => ['qr_token']]);
        $this->postJson("/api/students/{$lina->id}/authorized-persons", ['name' => 'X', 'relationship' => 'Uncle', 'phone' => '0501234567'])->assertUnprocessable();
        $this->assertTrue($this->notified($this->nurse(), 'authorized_person_added'));

        $this->as('parent2@schookeep.jo');
        $this->postJson("/api/students/{$lina->id}/authorized-persons", ['name' => 'X', 'relationship' => 'Uncle'])->assertNotFound();

        $this->as('nurse@schookeep.jo');
        $this->getJson("/api/students/{$lina->id}/authorized-persons")->assertOk()->assertJsonMissingPath('data.0.qr_token');
    }

    public function test_emergency_consent_goes_from_nurse_to_parent_and_back(): void
    {
        $yousef = $this->student('Yousef Haddad');
        $this->as('nurse@schookeep.jo');
        $id = $this->postJson('/api/emergency-consents', ['student_id' => $yousef->id, 'details' => 'Swelling after lunch. May we take him to hospital?'])
            ->assertCreated()->json('data.id');
        $this->assertTrue($this->notified($this->omar(), 'emergency_consent'));

        $this->as('parent2@schookeep.jo');
        $this->postJson("/api/emergency-consents/$id/respond", ['status' => 'approved'])->assertNotFound();
        $this->as('parent@schookeep.jo');
        $this->postJson("/api/emergency-consents/$id/respond", ['status' => 'approved'])->assertOk();
        $this->postJson("/api/emergency-consents/$id/respond", ['status' => 'declined'])->assertStatus(409);
        $this->assertTrue($this->notified($this->nurse(), 'emergency_consent_answered'));
        $this->assertSame('approved', EmergencyConsent::find($id)->status);
    }

    public function test_early_dismissal_by_bus_reaches_the_parent_and_the_driver(): void
    {
        $kareem = $this->student('Kareem Nasser');
        $route = BusRoute::where('bus_number', 'JO-12')->first();
        $this->as('nurse@schookeep.jo');
        $this->postJson('/api/early-dismissals', ['student_id' => $kareem->id, 'reason' => 'Fever', 'dismiss_at' => now()->addHour()->toIso8601String(),
            'pickup_method' => 'bus', 'bus_route_id' => BusRoute::where('bus_number', 'JO-17')->first()->id])->assertUnprocessable();
        $id = $this->postJson('/api/early-dismissals', ['student_id' => $kareem->id, 'reason' => 'Fever', 'dismiss_at' => now()->addHour()->toIso8601String(),
            'pickup_method' => 'bus', 'bus_route_id' => $route->id])->assertCreated()->json('data.id');

        $khaled = User::where('email', 'bus@schookeep.jo')->first();
        $this->assertTrue($this->notified($khaled, 'early_dismissal'));
        $this->assertTrue($this->notified(User::where('email', 'parent2@schookeep.jo')->first(), 'early_dismissal'));

        Sanctum::actingAs($khaled);
        $this->getJson('/api/early-dismissals')->assertJsonCount(1, 'data');
        $this->postJson("/api/early-dismissals/$id/acknowledge")->assertOk();
        $this->as('bus2@schookeep.jo');
        $this->postJson("/api/early-dismissals/$id/acknowledge")->assertNotFound();
        $this->as('parent2@schookeep.jo');
        $this->postJson("/api/early-dismissals/$id/acknowledge")->assertOk()->assertJsonPath('data.status', 'acknowledged');
    }

    public function test_messages_reach_only_their_audience(): void
    {
        $this->as('parent@schookeep.jo');
        $this->postJson('/api/messages', ['subject' => 'Hi all', 'body' => 'x', 'recipient_type' => 'sector', 'target_sector' => 'all_parents'])->assertUnprocessable();
        $sara = User::where('email', 'parent2@schookeep.jo')->first();
        $this->postJson('/api/messages', ['subject' => 'Hi', 'body' => 'x', 'recipient_id' => $sara->id])->assertUnprocessable();
        $private = $this->postJson('/api/messages', ['subject' => 'Lina allergy', 'body' => 'Question'])->assertCreated()
            ->assertJsonPath('data.recipient_type', 'nurses')->json('data.id');
        $this->assertTrue($this->notified($this->nurse(), 'message'));

        $this->as('nurse@schookeep.jo');
        $this->postJson('/api/messages', ['subject' => 'Grade 4 trip', 'body' => 'Consent needed', 'recipient_type' => 'sector', 'target_sector' => 'grade_4'])->assertCreated();
        $this->postJson("/api/messages/$private/reply", ['body' => 'Answer'])->assertCreated();
        $this->assertTrue($this->notified($this->omar(), 'message'));
        $this->assertTrue($this->notified($sara, 'message'));
        $this->assertFalse($this->notified(User::where('email', 'bus@schookeep.jo')->first(), 'message'));

        Sanctum::actingAs($sara);
        $subjects = collect($this->getJson('/api/messages')->json('data'))->pluck('subject');
        $this->assertContains('Grade 4 trip', $subjects);
        $this->assertNotContains('Lina allergy', $subjects);
        $this->getJson("/api/messages/$private")->assertNotFound();
    }

    public function test_a_parent_joins_with_the_nurses_invitation_code(): void
    {
        $maya = $this->student('Maya Saleh');
        $this->postJson('/api/auth/invitations/verify', ['code' => 'maya2026'])->assertOk()->assertJsonPath('student_first_name', 'Maya');
        $this->postJson('/api/auth/invitations/accept', ['code' => 'MAYA2026', 'name' => 'Hiba Saleh', 'email' => 'hiba@example.jo', 'password' => 'secret-pass'])
            ->assertCreated()->assertJsonPath('user.role', 'parent')->assertJsonPath('user.children.0.id', $maya->id);
        $this->postJson('/api/auth/invitations/accept', ['code' => 'MAYA2026', 'name' => 'X', 'email' => 'x@example.jo', 'password' => 'secret-pass'])->assertUnprocessable();
        $this->assertTrue($this->notified($this->nurse(), 'parent_joined'));

        $this->as('nurse@schookeep.jo');
        $code = $this->postJson('/api/parent-invitations', ['student_id' => $maya->id, 'name' => 'Ali Saleh', 'relationship' => 'father'])
            ->assertCreated()->json('data.code');
        $this->assertSame(8, strlen($code));
    }

    public function test_the_nurse_keeps_accounts_and_students(): void
    {
        $nurse = $this->as('nurse@schookeep.jo');
        $this->postJson('/api/staff', ['name' => 'New Driver', 'email' => 'd3@schookeep.jo', 'role' => 'bus_driver'])
            ->assertCreated()->assertJsonStructure(['temporary_password']);
        $this->postJson('/api/staff', ['name' => 'P', 'email' => 'p@schookeep.jo', 'role' => 'principal'])->assertUnprocessable();
        $this->postJson('/api/staff', ['name' => 'P', 'email' => 'p@schookeep.jo', 'role' => 'parent'])->assertUnprocessable();

        $other = User::where('email', 'nurse2@schookeep.jo')->first();
        $this->postJson("/api/staff/{$other->id}/deactivate")->assertOk();
        $this->postJson("/api/staff/{$nurse->id}/deactivate")->assertUnprocessable();

        $this->postJson('/api/students/import', ['students' => [
            ['name' => 'Rami Hijazi', 'grade' => '1', 'national_id' => '2099999901'],
            ['name' => 'Bad ID', 'national_id' => '12'],
        ]])->assertCreated()->assertJsonPath('created_count', 1)->assertJsonPath('failed_count', 1);
        $this->postJson('/api/students/promote', [])->assertOk();

        $this->as('parent@schookeep.jo');
        $this->postJson('/api/students', ['name' => 'X'])->assertForbidden();
        $this->postJson('/api/students/promote', [])->assertForbidden();
    }

    public function test_concern_reports_go_to_the_nurse_and_reporters_see_only_their_own(): void
    {
        $yousef = $this->student('Yousef Haddad');
        $this->as('parent@schookeep.jo');
        $id = $this->postJson('/api/bias-incidents', ['student_id' => $yousef->id, 'location' => 'playground', 'category' => 'bullying',
            'severity' => 'high', 'description' => 'Pushed every break.'])->assertCreated()->assertJsonPath('data.reporter_role', 'parent')->json('data.id');
        $this->assertTrue($this->notified($this->nurse(), 'concern_reported'));
        $this->getJson('/api/bias-incidents')->assertJsonCount(1, 'data');

        $this->as('nurse@schookeep.jo');
        $this->getJson('/api/bias-incidents')->assertJsonCount(2, 'data');
        $this->patchJson("/api/bias-incidents/$id/status", ['status' => 'under_review', 'counselor_notes' => 'Spoke to class teacher'])->assertOk();
        $this->assertTrue($this->notified($this->omar(), 'concern_updated'));

        $this->as('parent@schookeep.jo');
        $this->getJson("/api/bias-incidents/$id")->assertOk()->assertJsonMissingPath('data.counselor_notes');
        $this->patchJson("/api/bias-incidents/$id/status", ['status' => 'resolved'])->assertForbidden();
        $this->as('parent2@schookeep.jo');
        $this->getJson("/api/bias-incidents/$id")->assertNotFound();
    }

    public function test_the_nurse_issues_advisories_and_every_family_and_driver_is_told(): void
    {
        $this->as('parent@schookeep.jo');
        $this->postJson('/api/weather-advisories', ['kind' => 'heat', 'message' => 'x'])->assertForbidden();
        $this->as('nurse@schookeep.jo');
        $this->postJson('/api/weather-advisories', ['kind' => 'snow', 'severity' => 'warning', 'message' => 'Snow expected: school closes at 11:00.',
            'message_ar' => 'ثلوج متوقعة: تغلق المدرسة الساعة 11:00.'])->assertCreated();
        foreach (['parent@schookeep.jo', 'parent2@schookeep.jo', 'bus@schookeep.jo', 'bus2@schookeep.jo'] as $email) {
            $this->assertTrue($this->notified(User::where('email', $email)->first(), 'advisory'), $email);
        }
        $ar = AppNotification::where('user_id', User::where('email', 'parent2@schookeep.jo')->first()->id)->where('type', 'advisory')->first();
        $this->assertStringContainsString('ثلوج', $ar->body);
    }

    public function test_actions_are_recorded_in_the_schools_audit_log(): void
    {
        $this->as('nurse@schookeep.jo');
        $this->postJson('/api/clinic-visits', ['student_id' => $this->student('Lina Haddad')->id, 'reason' => 'Stomach ache'])->assertCreated();
        $this->assertTrue(AuditLog::where('action', 'clinic_visit.created')->exists());
        $this->getJson('/api/audit-logs')->assertOk()->assertJsonFragment(['action' => 'clinic_visit.created']);
        $this->assertTrue($this->notified($this->omar(), 'clinic_visit'));
    }

    public function test_nurse_can_reset_a_parent_password_but_a_parent_cannot(): void
    {
        $nurse = User::where('email', 'nurse@schookeep.jo')->first();
        $parent = User::where('email', 'parent@schookeep.jo')->first();
        $other = User::where('email', 'parent2@schookeep.jo')->first();

        $this->actingAs($other)->postJson("/api/parents/{$parent->id}/reset-password")->assertForbidden();

        $temp = $this->actingAs($nurse)->postJson("/api/parents/{$parent->id}/reset-password")
            ->assertOk()->json('temporary_password');
        $this->assertTrue(\Illuminate\Support\Facades\Hash::check($temp, $parent->fresh()->password));
    }

    public function test_driver_gets_only_severe_allergies_and_finish_lists_children_on_board(): void
    {
        $driver = User::where('email', 'bus@schookeep.jo')->first();
        $route = BusRoute::where('driver_id', $driver->id)->first();
        $student = $route->students()->first();
        $student->allergens()->delete();
        $student->allergens()->create(['allergen' => 'Sesame', 'severity' => 'life_threatening', 'notes' => 'EpiPen in bag']);
        $student->allergens()->create(['allergen' => 'Dust', 'severity' => 'mild']);

        $riders = collect($this->actingAs($driver)->getJson("/api/bus-routes/{$route->id}")->assertOk()->json('data.students'));
        $rider = $riders->firstWhere('id', $student->id);
        $this->assertSame(['Sesame'], collect($rider['allergens'])->pluck('allergen')->all());
        $this->assertNull($rider['allergens'][0]['notes']);
        $this->assertArrayNotHasKey('medical_summary', $rider);

        $this->actingAs($driver)->postJson("/api/bus-routes/{$route->id}/start")->assertOk();
        $this->actingAs($driver)->postJson("/api/bus-routes/{$route->id}/events", [
            'student_id' => $student->id, 'type' => 'boarding', 'status' => 'boarded',
        ])->assertCreated();
        $this->actingAs($driver)->postJson("/api/bus-routes/{$route->id}/finish")
            ->assertOk()->assertJsonPath('still_on_board', [$student->name]);
    }

    public function test_group_message_read_state_is_per_parent(): void
    {
        $nurse = User::where('email', 'nurse@schookeep.jo')->first();
        $omar = User::where('email', 'parent@schookeep.jo')->first();
        $sara = User::where('email', 'parent2@schookeep.jo')->first();

        $id = $this->actingAs($nurse)->postJson('/api/messages', [
            'subject' => 'Flu season', 'body' => 'Please keep sick children at home.',
            'recipient_type' => 'sector', 'target_sector' => 'all_parents',
        ])->assertCreated()->json('data.id');

        $this->actingAs($omar)->postJson("/api/messages/{$id}/read")->assertOk()->assertJsonPath('data.status', 'read');
        $this->actingAs($sara)->getJson("/api/messages/{$id}")->assertOk()->assertJsonPath('data.status', 'unread');
        $unread = collect($this->actingAs($sara)->getJson('/api/messages?status=unread')->json('data'))->pluck('id');
        $this->assertContains($id, $unread);
        $unreadOmar = collect($this->actingAs($omar)->getJson('/api/messages?status=unread')->json('data'))->pluck('id');
        $this->assertNotContains($id, $unreadOmar);
    }

    public function test_privacy_acceptance_is_recorded(): void
    {
        $omar = User::where('email', 'parent@schookeep.jo')->first();
        $this->actingAs($omar)->postJson('/api/auth/privacy', ['version' => 'jo-2026-12'])
            ->assertOk()->assertJsonPath('user.privacy_version', 'jo-2026-12');
        $this->assertNotNull($omar->fresh()->privacy_accepted_at);
    }
}
