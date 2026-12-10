<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\AuthorizedPersonResource;
use App\Models\AuthorizedPerson;
use App\Models\Student;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

/**
 * People a parent allows to collect their child. Each gets a QR code that the
 * nurse (gate) or the bus driver (stop) scans.
 */
class AuthorizedPersonController extends Controller
{
    /// GET /api/students/{student}/authorized-persons — parent of the child, or nurse.
    public function index(Request $request, Student $student)
    {
        Access::student($request->user(), $student);

        return AuthorizedPersonResource::collection($student->authorizedPersons()->orderByDesc('is_active')->orderBy('name')->get());
    }

    private function rules(bool $creating): array
    {
        $req = $creating ? 'required' : 'sometimes';

        return [
            'name' => [$req, 'string', 'max:255'],
            'relationship' => [$req, 'string', 'max:64'],
            'phone' => ['nullable', 'string', 'regex:/^(\+9627|07)[789]\d{7}$/'],
            'national_id' => ['nullable', 'string', 'max:20'],
            'photo_url' => ['nullable', 'string', 'max:2048'],
        ];
    }

    /// POST /api/students/{student}/authorized-persons — parent.
    public function store(Request $request, Student $student)
    {
        $user = $request->user();
        abort_unless(Access::isGuardian($user, $student), 404);
        $data = $request->validate($this->rules(true), ['phone.regex' => 'Enter a Jordanian mobile number, for example 07X XXX XXXX.']);

        $person = $student->authorizedPersons()->create($data + [
            'qr_token' => 'SKJ-'.Str::random(32),
            'is_active' => true,
        ]);
        Audit::record($user, 'authorized_person.added', $person);
        Notify::send(Access::nurses($student->school_id), 'authorized_person_added',
            ['New authorised person', "{$user->name} allowed {$person->name} ({$person->relationship}) to collect {$student->name}."],
            ['شخص مفوض جديد', "سمح {$user->name} لـ {$person->name} ({$person->relationship}) باستلام {$student->name}."],
            ['authorized_person_id' => $person->id, 'student_id' => $student->id]);

        return (new AuthorizedPersonResource($person))->response()->setStatusCode(201);
    }

    /// PATCH /api/authorized-persons/{person} — parent.
    public function update(Request $request, AuthorizedPerson $person)
    {
        abort_unless(Access::isGuardian($request->user(), $person->student_id), 404);
        $person->update($request->validate($this->rules(false)));
        Audit::record($request->user(), 'authorized_person.updated', $person);

        return new AuthorizedPersonResource($person);
    }

    /// POST /api/authorized-persons/{person}/deactivate — parent. The QR stops working at once.
    public function deactivate(Request $request, AuthorizedPerson $person)
    {
        abort_unless(Access::isGuardian($request->user(), $person->student_id), 404);
        $person->update(['is_active' => false]);
        Audit::record($request->user(), 'authorized_person.deactivated', $person);

        return new AuthorizedPersonResource($person);
    }

    /// POST /api/authorized-persons/{person}/new-code — parent; the old QR stops working.
    public function regenerate(Request $request, AuthorizedPerson $person)
    {
        abort_unless(Access::isGuardian($request->user(), $person->student_id), 404);
        $person->update(['qr_token' => 'SKJ-'.Str::random(32)]);
        Audit::record($request->user(), 'authorized_person.new_code', $person);

        return new AuthorizedPersonResource($person);
    }
}
