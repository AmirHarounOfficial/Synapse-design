<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\PickupResource;
use App\Models\AuthorizedPerson;
use App\Models\BusRoute;
use App\Models\Pickup;
use App\Models\Student;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * Handing a child over (the Saudi security role's work):
 *  - at the school gate, by the nurse;
 *  - at a bus stop, by the driver of that route.
 * Scan the authorised person's QR → check the photo → release or refuse.
 * The parents are told every time.
 */
class PickupController extends Controller
{
    /// GET /api/pickups?status=&student_id=&date=
    public function index(Request $request)
    {
        $user = $request->user();
        $query = Access::scope(Pickup::query(), $user)->with(['student', 'authorizedPerson']);
        if ($user->isDriver()) {
            $query->whereIn('bus_route_id', $user->drivenRoutes()->select('id'));
        }
        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->filled('date')) {
            $query->whereDate('created_at', $request->string('date'));
        }

        return PickupResource::collection($query->latest()->paginate(50));
    }

    public function show(Request $request, Pickup $pickup)
    {
        Access::student($request->user(), $pickup->student_id);

        return new PickupResource($pickup->load(['student', 'authorizedPerson', 'handler']));
    }

    /** The route (for a driver) on which the student rides, or null at the gate. */
    private function routeFor(User $user, ?int $routeId, int $studentId): ?BusRoute
    {
        if (! $user->isDriver()) {
            return null;
        }
        $route = BusRoute::where('driver_id', $user->id)
            ->whereHas('students', fn ($q) => $q->where('students.id', $studentId))
            ->when($routeId, fn ($q) => $q->whereKey($routeId))
            ->first();
        abort_if($route === null, 403, 'This student is not on your route.');

        return $route;
    }

    /// POST /api/pickups/scan {qr_token, bus_route_id?} — nurse at the gate, driver at a stop.
    public function scan(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'qr_token' => ['required', 'string', 'max:255'],
            'bus_route_id' => ['nullable', 'integer'],
            'stop_name' => ['nullable', 'string', 'max:255'],
        ]);

        $person = AuthorizedPerson::where('qr_token', $data['qr_token'])->first();
        if ($person === null || ! $person->is_active || ! Access::canSee($user, $person->student_id)) {
            Audit::record($user, 'pickup.scan_rejected', null, ['reason' => $person ? 'inactive_or_not_yours' : 'unknown_qr']);

            return response()->json([
                'message' => 'QR code not recognised, or this person may no longer collect the child. Do not release the child.',
                'status' => 'denied',
            ], 404);
        }
        $route = $this->routeFor($user, $data['bus_route_id'] ?? null, $person->student_id);

        $pickup = Pickup::create([
            'student_id' => $person->student_id,
            'authorized_person_id' => $person->id,
            'handled_by' => $user->id,
            'method' => 'qr',
            'status' => 'verified',
            'location' => $route ? 'bus_stop' : 'gate',
            'bus_route_id' => $route?->id,
            'stop_name' => $data['stop_name'] ?? $route?->students()->whereKey($person->student_id)->first()?->pivot->stop_name,
        ]);
        Audit::record($user, 'pickup.verified', $pickup);

        return (new PickupResource($pickup->load(['student.allergens', 'authorizedPerson'])))->response()->setStatusCode(201);
    }

    /// POST /api/pickups/manual {student_id, collector_name, relationship?, notes?} — nurse, when the QR is not available.
    public function manual(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'authorized_person_id' => ['nullable', 'integer'],
            'collector_name' => ['required', 'string', 'max:255'],
            'relationship' => ['nullable', 'string', 'max:64'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);
        $student = Access::student($user, $data['student_id']);
        $person = isset($data['authorized_person_id'])
            ? $student->authorizedPersons()->whereKey($data['authorized_person_id'])->where('is_active', true)->first()
            : null;

        $pickup = Pickup::create([
            'student_id' => $student->id,
            'authorized_person_id' => $person?->id,
            'handled_by' => $user->id,
            'method' => 'manual',
            'status' => 'released',
            'released_at' => now(),
            'location' => 'gate',
            'notes' => trim("Collected by {$data['collector_name']}".(isset($data['relationship']) ? " ({$data['relationship']})" : '').'. '.($data['notes'] ?? '')),
        ]);
        Audit::record($user, 'pickup.released_manual', $pickup, ['collector' => $data['collector_name']]);
        $this->notifyReleased($pickup, $student, $data['collector_name'], $user);

        return (new PickupResource($pickup->load(['student', 'authorizedPerson'])))->response()->setStatusCode(201);
    }

    /// POST /api/pickups/{pickup}/release
    public function release(Request $request, Pickup $pickup)
    {
        $user = $request->user();
        $student = Access::student($user, $pickup->student_id);
        abort_unless($pickup->status === 'verified', 409, 'Only a verified pickup can be released.');
        if ($user->isDriver()) {
            abort_unless($pickup->handled_by === $user->id, 403);
        }

        $pickup->update(['status' => 'released', 'released_at' => now(), 'handled_by' => $user->id]);
        if ($pickup->bus_route_id) {
            $pickup->busRoute->events()->create([
                'student_id' => $student->id,
                'type' => 'deboarding',
                'status' => 'deboarded',
                'stop_name' => $pickup->stop_name,
                'occurred_at' => now(),
                'parent_notified' => true,
            ]);
        }
        Audit::record($user, 'pickup.released', $pickup);
        $this->notifyReleased($pickup, $student, $pickup->authorizedPerson?->name ?? '—', $user);

        return new PickupResource($pickup->load(['student', 'authorizedPerson']));
    }

    /// POST /api/pickups/{pickup}/deny {reason}
    public function deny(Request $request, Pickup $pickup)
    {
        $user = $request->user();
        $student = Access::student($user, $pickup->student_id);
        abort_unless(in_array($pickup->status, ['pending', 'verified'], true), 409, 'This pickup is already closed.');
        $data = $request->validate(['reason' => ['required', 'string', 'max:500']]);

        $pickup->update(['status' => 'denied', 'handled_by' => $user->id, 'notes' => $data['reason']]);
        Audit::record($user, 'pickup.denied', $pickup, ['reason' => $data['reason']]);
        $this->alert($student, $user, 'pickup_denied',
            ['Pickup refused', "We did not release {$student->name}: {$data['reason']}. Your child is safe with ".($user->isDriver() ? 'the bus driver.' : 'the school.')],
            ['تم رفض الاستلام', "لم نسلّم {$student->name}: {$data['reason']}. طفلك بأمان ".($user->isDriver() ? 'مع سائق الحافلة.' : 'في المدرسة.')],
            ['pickup_id' => $pickup->id, 'student_id' => $student->id]);

        return new PickupResource($pickup->load(['student', 'authorizedPerson']));
    }

    /// POST /api/pickups/no-show {student_id, bus_route_id?, stop_name?} — driver: nobody was at the stop.
    public function noShow(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'bus_route_id' => ['nullable', 'integer'],
            'stop_name' => ['nullable', 'string', 'max:255'],
        ]);
        $route = $this->routeFor($user, $data['bus_route_id'] ?? null, $data['student_id']);
        $student = Student::findOrFail($data['student_id']);

        $pickup = Pickup::create([
            'student_id' => $student->id,
            'handled_by' => $user->id,
            'method' => 'manual',
            'status' => 'no_show',
            'location' => 'bus_stop',
            'bus_route_id' => $route->id,
            'stop_name' => $data['stop_name'] ?? $route->students()->whereKey($student->id)->first()?->pivot->stop_name,
            'notes' => 'No authorised person at the stop. The child stays on the bus.',
        ]);
        Audit::record($user, 'pickup.no_show', $pickup);
        $this->alert($student, $user, 'pickup_no_show',
            ['Nobody at the bus stop', "Nobody was at {$pickup->stop_name} to collect {$student->name}. Your child stays on the bus. Please call the school."],
            ['لا أحد في موقف الحافلة', "لم يكن أحد في {$pickup->stop_name} لاستلام {$student->name}. سيبقى طفلك في الحافلة. يرجى الاتصال بالمدرسة."],
            ['pickup_id' => $pickup->id, 'student_id' => $student->id]);

        return (new PickupResource($pickup->load(['student'])))->response()->setStatusCode(201);
    }

    private function notifyReleased(Pickup $pickup, Student $student, string $collector, User $by): void
    {
        $time = now()->timezone(config('app.timezone'))->format('H:i');
        $where = $pickup->location === 'bus_stop' ? ($pickup->stop_name ?: 'the bus stop') : 'the school gate';
        $whereAr = $pickup->location === 'bus_stop' ? ($pickup->stop_name ?: 'موقف الحافلة') : 'بوابة المدرسة';
        Notify::send(Access::guardians($student), 'pickup_released',
            ['Child collected', "{$student->name} was collected by {$collector} at {$where} at {$time}."],
            ['تم استلام الطفل', "استلم {$collector} الطالب {$student->name} عند {$whereAr} الساعة {$time}."],
            ['pickup_id' => $pickup->id, 'student_id' => $student->id], $by);
    }

    /** Parents and the school nurses must both know when a handover fails. */
    private function alert(Student $student, User $by, string $type, array $en, array $ar, array $data): void
    {
        Notify::send(Access::guardians($student), $type, $en, $ar, $data, $by);
        Notify::send(Access::nurses($student->school_id), $type,
            [$en[0], "{$student->name}: ".$en[1]], [$ar[0], "{$student->name}: ".$ar[1]], $data, $by);
    }
}
