<?php

namespace Database\Seeders;

use App\Enums\Role;
use App\Models\ActivityRestriction;
use App\Models\AuthorizedPerson;
use App\Models\BiasIncident;
use App\Models\BusRoute;
use App\Models\ChatbotConversation;
use App\Models\ClinicVisit;
use App\Models\Document;
use App\Models\DoseAdministration;
use App\Models\EmergencyConsent;
use App\Models\EquipmentItem;
use App\Models\Medication;
use App\Models\Message;
use App\Models\ParentInvitation;
use App\Models\School;
use App\Models\Student;
use App\Models\User;
use App\Models\WeatherAdvisory;
use Illuminate\Database\Seeder;

/**
 * SchooKeep Jordan demo: one school in Amman with the three roles, two
 * families, two bus routes and examples of every hand-off. Demo password for
 * every account: `password` (development only).
 */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $school = School::updateOrCreate(['code' => 'JO-AMN-001'], [
            'name' => 'Amman Model School',
            'name_ar' => 'مدرسة عمّان النموذجية',
            'region' => 'Amman',
            'curriculum' => 'Jordanian National',
            'license_authority' => 'Ministry of Education (Jordan)',
            'address' => 'Khalda, Amman',
            'phone' => '+962 6 555 0100',
            'ramadan_mode' => false,
        ]);

        $user = fn (string $email, Role $role, string $name, string $nameAr, string $phone, array $extra = []) => User::updateOrCreate(
            ['email' => $email],
            $extra + [
                'name' => $name, 'name_ar' => $nameAr, 'role' => $role->value, 'school_id' => $school->id,
                'phone' => $phone, 'password' => 'password', 'is_active' => true, 'locale' => 'ar',
            ],
        );
        $nurse = $user('nurse@schookeep.jo', Role::Nurse, 'Rania Al-Khatib', 'رانيا الخطيب', '+962 79 555 0001',
            ['title' => 'School Nurse', 'license_number' => 'JNC-2019-4471', 'license_authority' => 'Jordan Nursing Council', 'locale' => 'en']);
        $user('nurse2@schookeep.jo', Role::Nurse, 'Hana Odeh', 'هناء عودة', '+962 78 555 0002',
            ['title' => 'School Nurse', 'license_number' => 'JNC-2021-1180', 'license_authority' => 'Jordan Nursing Council']);
        $omar = $user('parent@schookeep.jo', Role::Parent, 'Omar Haddad', 'عمر حداد', '+962 79 555 0111', ['locale' => 'en']);
        $sara = $user('parent2@schookeep.jo', Role::Parent, 'Sara Nasser', 'سارة ناصر', '+962 77 555 0122');
        $khaled = $user('bus@schookeep.jo', Role::BusDriver, 'Khaled Mahmoud', 'خالد محمود', '+962 79 555 0101', ['locale' => 'en']);
        $ahmad = $user('bus2@schookeep.jo', Role::BusDriver, 'Ahmad Al-Zoubi', 'أحمد الزعبي', '+962 78 555 0102');

        $students = [];
        foreach ([
            'yousef' => ['Yousef Haddad', 'يوسف حداد', '4', 'A', 'male', 'O+', '2015-03-12'],
            'lina' => ['Lina Haddad', 'لينا حداد', '2', 'B', 'female', 'O+', '2017-09-02'],
            'kareem' => ['Kareem Nasser', 'كريم ناصر', '4', 'A', 'male', 'A+', '2015-06-21'],
            'maya' => ['Maya Saleh', 'مايا صالح', '5', 'A', 'female', 'B+', '2014-01-30'],
            'tamer' => ['Tamer Abbadi', 'تامر العبادي', '3', 'C', 'male', 'AB+', '2016-11-08'],
            'noor' => ['Noor Qasem', 'نور قاسم', '6', 'B', 'female', 'O-', '2013-05-17'],
        ] as $key => [$name, $nameAr, $grade, $section, $gender, $blood, $dob]) {
            $students[$key] = Student::updateOrCreate(['national_id' => '20'.str_pad((string) (count($students) + 1), 8, '0', STR_PAD_LEFT)], [
                'school_id' => $school->id, 'name' => $name, 'name_ar' => $nameAr, 'grade' => $grade, 'section' => $section,
                'gender' => $gender, 'blood_type' => $blood, 'date_of_birth' => $dob, 'curriculum' => 'Jordanian National',
                'profile_active' => true,
            ]);
        }
        ['yousef' => $yousef, 'lina' => $lina, 'kareem' => $kareem, 'maya' => $maya, 'tamer' => $tamer, 'noor' => $noor] = $students;
        $yousef->update(['medical_summary' => 'Peanut allergy (carries adrenaline pen). Mild asthma.']);
        $yousef->allergens()->firstOrCreate(['allergen' => 'Peanuts'], ['allergen_ar' => 'الفول السوداني', 'severity' => 'life_threatening', 'notes' => 'Adrenaline pen in the clinic']);
        $kareem->allergens()->firstOrCreate(['allergen' => 'Penicillin'], ['allergen_ar' => 'البنسلين', 'severity' => 'severe']);

        $omar->children()->syncWithoutDetaching([
            $yousef->id => ['relationship' => 'father', 'is_primary' => true, 'can_pickup' => true],
            $lina->id => ['relationship' => 'father', 'is_primary' => true, 'can_pickup' => true],
        ]);
        $sara->children()->syncWithoutDetaching([$kareem->id => ['relationship' => 'mother', 'is_primary' => true, 'can_pickup' => true]]);

        // People allowed to collect the children (QR codes the nurse or driver scans).
        foreach ([
            [$yousef, 'Omar Haddad', 'Father', '0795550111', 'SKJ-DEMO-YOUSEF-FATHER'],
            [$yousef, 'Fatima Haddad', 'Grandmother', '0775550133', 'SKJ-DEMO-YOUSEF-GRANDMOTHER'],
            [$lina, 'Omar Haddad', 'Father', '0795550111', 'SKJ-DEMO-LINA-FATHER'],
            [$kareem, 'Sara Nasser', 'Mother', '0775550122', 'SKJ-DEMO-KAREEM-MOTHER'],
        ] as [$student, $name, $relationship, $phone, $token]) {
            AuthorizedPerson::updateOrCreate(['qr_token' => $token], [
                'student_id' => $student->id, 'name' => $name, 'relationship' => $relationship, 'phone' => $phone, 'is_active' => true,
            ]);
        }

        // Bus routes, riders and stops.
        $route1 = BusRoute::updateOrCreate(['school_id' => $school->id, 'name' => "Route 1 — Khalda / Tla' Al-Ali"],
            ['driver_id' => $khaled->id, 'bus_number' => 'JO-12', 'period' => 'afternoon', 'status' => 'scheduled']);
        $route1->students()->sync([
            $yousef->id => ['stop_name' => 'Khalda Circle', 'stop_order' => 1],
            $lina->id => ['stop_name' => 'Khalda Circle', 'stop_order' => 1],
            $kareem->id => ['stop_name' => "Tla' Al-Ali Mosque", 'stop_order' => 2],
            $maya->id => ['stop_name' => 'Wasfi Al-Tal Street', 'stop_order' => 3],
        ]);
        $route2 = BusRoute::updateOrCreate(['school_id' => $school->id, 'name' => 'Route 2 — Sweileh'],
            ['driver_id' => $ahmad->id, 'bus_number' => 'JO-17', 'period' => 'afternoon', 'status' => 'scheduled']);
        $route2->students()->sync([
            $tamer->id => ['stop_name' => 'Sweileh Roundabout', 'stop_order' => 1],
            $noor->id => ['stop_name' => 'University Street', 'stop_order' => 2],
        ]);

        // Documents. The demo files are placeholders.
        $doc = fn (Student $s, string $type, string $title, string $status, User $by, ?User $reviewer = null) => Document::firstOrCreate(
            ['student_id' => $s->id, 'title' => $title],
            ['type' => $type, 'file_path' => 'documents/demo-'.$type.'.pdf', 'status' => $status, 'uploaded_by' => $by->id,
                'reviewed_by' => $reviewer?->id, 'reviewed_at' => $reviewer ? now()->subDays(3) : null,
                'expiry_date' => $type === 'vaccination' ? null : now()->addMonths(6)->toDateString()],
        );
        $yousefRx = $doc($yousef, 'prescription', 'Prescription — adrenaline pen and inhaler', 'approved', $omar, $nurse);
        $linaRx = $doc($lina, 'prescription', 'Prescription — cetirizine', 'approved', $omar, $nurse);
        $doc($kareem, 'vaccination', 'Vaccination card', 'pending', $sara);

        // Medications: one of each state of the parent → nurse approval.
        $med = fn (Student $s, array $attrs) => Medication::updateOrCreate(['student_id' => $s->id, 'name' => $attrs['name']], $attrs);
        $med($yousef, ['name' => 'Adrenaline auto-injector', 'name_ar' => 'قلم الأدرينالين', 'dosage' => '0.3 mg', 'route' => 'intramuscular',
            'instructions' => 'Only for a severe allergic reaction. Call 911 after use.', 'status' => 'approved', 'prescribed_by' => 'Dr. Laith Barakat',
            'created_by' => $omar->id, 'parent_authorized_by' => $omar->id, 'parent_authorized_at' => now()->subDays(10),
            'prescription_document_id' => $yousefRx->id, 'approved_by' => $nurse->id, 'approved_at' => now()->subDays(9),
            'supply_count' => 2, 'low_supply_threshold' => 1]);
        $med($yousef, ['name' => 'Salbutamol inhaler', 'name_ar' => 'بخاخ سالبيوتامول', 'dosage' => '2 puffs', 'route' => 'inhaled',
            'instructions' => 'Before sport or when wheezing.', 'status' => 'pending', 'prescribed_by' => 'Dr. Laith Barakat',
            'created_by' => $omar->id, 'parent_authorized_by' => $omar->id, 'parent_authorized_at' => now()->subHours(5),
            'prescription_document_id' => $yousefRx->id]);
        $cetirizine = $med($lina, ['name' => 'Cetirizine', 'name_ar' => 'سيتريزين', 'dosage' => '5 mg', 'route' => 'oral',
            'instructions' => 'Once a day at noon.', 'status' => 'approved', 'prescribed_by' => 'Dr. Dana Khoury',
            'created_by' => $nurse->id, 'parent_authorized_by' => $omar->id, 'parent_authorized_at' => now()->subDays(20),
            'prescription_document_id' => $linaRx->id, 'approved_by' => $nurse->id, 'approved_at' => now()->subDays(19),
            'supply_count' => 12, 'low_supply_threshold' => 3, 'start_date' => now()->subDays(19)->toDateString()]);
        $cetirizine->doses()->firstOrCreate(['scheduled_time' => '12:00'], ['label' => 'Noon', 'days_of_week' => ['sun', 'mon', 'tue', 'wed', 'thu']]);
        $med($kareem, ['name' => 'Ibuprofen', 'name_ar' => 'إيبوبروفين', 'dosage' => '200 mg', 'route' => 'oral',
            'instructions' => 'For headache, at most once a day.', 'status' => 'pending', 'created_by' => $nurse->id]);
        DoseAdministration::firstOrCreate(['medication_id' => $cetirizine->id, 'scheduled_for' => now()->subDay()->setTime(12, 0)], [
            'student_id' => $lina->id, 'administered_by' => $nurse->id, 'administered_at' => now()->subDay()->setTime(12, 5), 'status' => 'given',
        ]);

        // Clinic visits and an emergency consent waiting for a parent.
        $visit = ClinicVisit::firstOrCreate(['student_id' => $kareem->id, 'reason' => 'Headache'], [
            'school_id' => $school->id, 'nurse_id' => $nurse->id, 'reason_ar' => 'صداع', 'severity' => 'low',
            'visited_at' => now()->setTime(9, 40), 'outcome' => 'resting', 'notes' => 'Rested 20 minutes, drank water.',
        ]);
        ClinicVisit::firstOrCreate(['student_id' => $yousef->id, 'reason' => 'Fell in the playground'], [
            'school_id' => $school->id, 'nurse_id' => $nurse->id, 'reason_ar' => 'سقوط في الساحة', 'severity' => 'medium',
            'visited_at' => now()->subDay()->setTime(10, 15), 'outcome' => 'returned_to_class', 'notes' => 'Grazed knee cleaned and dressed.',
        ]);
        EmergencyConsent::firstOrCreate(['student_id' => $kareem->id, 'status' => 'pending'], [
            'clinic_visit_id' => $visit->id, 'requested_by' => $nurse->id,
            'details' => 'Headache is not improving. May we give paracetamol and call you to collect Kareem?',
        ]);

        ActivityRestriction::firstOrCreate(['student_id' => $yousef->id, 'type' => 'sport'], [
            'created_by' => $nurse->id, 'reason' => 'No sport while the knee heals.',
            'starts_on' => now()->subDay()->toDateString(), 'ends_on' => now()->addDays(10)->toDateString(), 'active' => true,
        ]);
        ParentInvitation::firstOrCreate(['code' => 'MAYA2026'], [
            'school_id' => $school->id, 'student_id' => $maya->id, 'name' => 'Hiba Saleh', 'phone' => '+962 79 555 0144',
            'relationship' => 'mother', 'invited_by' => $nurse->id, 'expires_at' => now()->addDays(14),
        ]);
        WeatherAdvisory::firstOrCreate(['school_id' => $school->id, 'kind' => 'dust'], [
            'severity' => 'advisory', 'active' => true, 'starts_at' => now()->startOfDay(),
            'message' => 'Dust today: outdoor sport is moved indoors. Children with asthma should carry their inhaler.',
            'message_ar' => 'غبار اليوم: نُقلت الرياضة إلى الداخل. على الأطفال المصابين بالربو حمل البخاخ.',
        ]);
        BiasIncident::firstOrCreate(['student_id' => $kareem->id, 'reporter_id' => $khaled->id], [
            'school_id' => $school->id, 'student_name' => $kareem->name, 'reporter_role' => 'bus_driver', 'reporter_name' => $khaled->name,
            'location' => 'bus', 'bus_route_number' => 'JO-12', 'category' => 'verbal', 'severity' => 'medium', 'status' => 'submitted',
            'description' => 'Two older students mocked Kareem on the way home. I separated them.',
            'immediate_action_taken' => 'Moved Kareem to the front seat.',
        ]);
        Message::firstOrCreate(['school_id' => $school->id, 'subject' => 'Flu vaccination day'], [
            'sender_id' => $nurse->id, 'sender_name' => $nurse->name, 'recipient_type' => 'sector', 'target_sector' => 'all_parents',
            'category' => 'health', 'status' => 'unread',
            'body' => 'The Ministry of Health team visits on Tuesday. Please upload the signed consent in the app by Monday.',
        ]);
        Message::firstOrCreate(['school_id' => $school->id, 'subject' => 'Inhaler at school'], [
            'sender_id' => $omar->id, 'sender_name' => $omar->name, 'recipient_type' => 'nurses',
            'category' => 'health', 'status' => 'unread',
            'body' => 'I sent a new inhaler with Yousef today. Could you keep it in the clinic?',
        ]);
        $chat = ChatbotConversation::firstOrCreate(['school_id' => $school->id, 'parent_id' => $sara->id, 'subject' => 'Sick note'], [
            'parent_name' => $sara->name, 'status' => 'pending', 'priority' => 'normal',
        ]);
        if (! $chat->messages()->exists()) {
            $chat->messages()->create(['sender' => 'parent', 'body' => 'Kareem was ill yesterday. Do I need a doctor\'s note?']);
        }

        foreach ([
            ['AED (Automated External Defibrillator)', 'emergency', 'Main Clinic', 'ok', 20],
            ['First Aid Kit (Main Clinic)', 'emergency', 'Main Clinic', 'ok', 10],
            ['First Aid Kit (Bus JO-12)', 'emergency', 'Bus JO-12', 'low', 40],
            ['First Aid Kit (Bus JO-17)', 'emergency', 'Bus JO-17', 'ok', 12],
            ['Adrenaline auto-injector (spare)', 'emergency', 'Main Clinic', 'expired', 120],
            ['Oxygen Tank', 'emergency', 'Main Clinic', 'ok', 29],
            ['Blood Pressure Monitor', 'diagnostic', 'Main Clinic', 'ok', 60],
            ['Digital Thermometers', 'diagnostic', 'Main Clinic', 'ok', 16],
            ['Nebulizer', 'diagnostic', 'Main Clinic', 'ok', 33],
            ['Eye Wash Station', 'safety', 'Science Lab', 'ok', 43],
            ['Fire Blanket', 'safety', 'Kitchen', 'missing', 60],
        ] as [$name, $category, $location, $status, $days]) {
            EquipmentItem::firstOrCreate(['school_id' => $school->id, 'name' => $name], [
                'category' => $category, 'location' => $location, 'status' => $status,
                'last_checked_at' => now()->subDays($days), 'checked_by' => $nurse->id,
            ]);
        }

        $this->call(PharmacyInventorySeeder::class);
    }
}
