<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\BusBoardingEventResource;
use App\Http\Resources\BusRouteResource;
use App\Models\BusRoute;
use App\Models\Student;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * Bus routes. The nurse sets them up (route, driver, riders and stops); the
 * driver runs them; parents follow their own children's trips.
 */
class BusRouteController extends Controller
{
    /// GET /api/bus-routes?period=&status=
    public function index(Request $request)
    {
        $query = Access::routes($request->user())->with('driver');

        if ($request->filled('period')) {
            $query->where('period', $request->string('period'));
        }
        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }

        return BusRouteResource::collection($query->withCount('students')->orderBy('name')->paginate(50));
    }

    /// GET /api/bus-routes/{bus_route}?date= — the route with its riders and that day's events.
    public function show(Request $request, BusRoute $busRoute)
    {
        $user = $request->user();
        abort_unless(Access::routes($user)->whereKey($busRoute->id)->exists(), 404);
        $date = $request->date('date') ?? today();
        $visible = Access::students($user)->select('students.id');

        $busRoute->load([
            'driver',
            'students' => fn ($q) => $q->whereIn('students.id', $visible)->with('allergens'),
            'events' => fn ($q) => $q->whereIn('student_id', $visible)->whereDate('occurred_at', $date)->with('student')->latest('occurred_at'),
        ]);

        return new BusRouteResource($busRoute);
    }

    private function rules(?BusRoute $route, int $schoolId): array
    {
        return [
            'name' => [$route ? 'sometimes' : 'required', 'string', 'max:255'],
            'bus_number' => ['nullable', 'string', 'max:32'],
            'period' => ['sometimes', 'in:morning,afternoon'],
            'driver_id' => ['nullable', 'integer', Rule::exists('users', 'id')
                ->where('school_id', $schoolId)->where('role', 'bus_driver')],
        ];
    }

    /// POST /api/bus-routes — nurse.
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate($this->rules(null, $user->school_id));
        $route = BusRoute::create($data + ['school_id' => $user->school_id, 'status' => 'scheduled']);
        Audit::record($user, 'bus_route.created', $route);
        $this->tellDriver($route, null);

        return (new BusRouteResource($route->load('driver')))->response()->setStatusCode(201);
    }

    /// PATCH /api/bus-routes/{bus_route} — nurse.
    public function update(Request $request, BusRoute $busRoute)
    {
        $user = $request->user();
        abort_unless($busRoute->school_id === $user->school_id, 404);
        $before = $busRoute->driver_id;
        $busRoute->update($request->validate($this->rules($busRoute, $user->school_id)));
        Audit::record($user, 'bus_route.updated', $busRoute);
        $this->tellDriver($busRoute, $before);

        return new BusRouteResource($busRoute->load('driver'));
    }

    /// DELETE /api/bus-routes/{bus_route} — nurse.
    public function destroy(Request $request, BusRoute $busRoute)
    {
        abort_unless($busRoute->school_id === $request->user()->school_id, 404);
        Audit::record($request->user(), 'bus_route.deleted', $busRoute, ['name' => $busRoute->name]);
        $busRoute->delete();

        return response()->noContent();
    }

    /// PUT /api/bus-routes/{bus_route}/students {students: [{student_id, stop_name?, stop_order?}]} — nurse.
    public function setStudents(Request $request, BusRoute $busRoute)
    {
        $user = $request->user();
        abort_unless($busRoute->school_id === $user->school_id, 404);
        $data = $request->validate([
            'students' => ['present', 'array'],
            'students.*.student_id' => ['required', 'integer', 'distinct', Rule::exists('students', 'id')->where('school_id', $user->school_id)],
            'students.*.stop_name' => ['nullable', 'string', 'max:255'],
            'students.*.stop_order' => ['nullable', 'integer', 'min:0'],
        ]);

        $busRoute->students()->sync(collect($data['students'])->mapWithKeys(fn ($s, $i) => [
            $s['student_id'] => ['stop_name' => $s['stop_name'] ?? null, 'stop_order' => $s['stop_order'] ?? $i],
        ])->all());
        Audit::record($user, 'bus_route.riders_set', $busRoute, ['count' => count($data['students'])]);

        return $this->show($request, $busRoute);
    }

    /// POST /api/bus-routes/{bus_route}/start — driver.
    public function start(Request $request, BusRoute $busRoute)
    {
        return $this->changeStatus($request, $busRoute, 'in_progress');
    }

    /// POST /api/bus-routes/{bus_route}/finish — driver.
    public function finish(Request $request, BusRoute $busRoute)
    {
        return $this->changeStatus($request, $busRoute, 'completed');
    }

    private function changeStatus(Request $request, BusRoute $busRoute, string $status)
    {
        $user = $request->user();
        abort_unless($busRoute->driver_id === $user->id, 404);
        $busRoute->update(['status' => $status]);
        Audit::record($user, 'bus_route.'.$status, $busRoute);

        $started = $status === 'in_progress';
        foreach ($busRoute->students as $student) {
            Notify::send(Access::guardians($student), $started ? 'bus_started' : 'bus_finished',
                [$started ? 'The bus has left' : 'Bus trip finished', $started
                    ? "{$busRoute->name} ({$busRoute->bus_number}) is on its way."
                    : "{$busRoute->name} has finished its trip."],
                [$started ? 'انطلقت الحافلة' : 'انتهت رحلة الحافلة', $started
                    ? "{$busRoute->name} ({$busRoute->bus_number}) في الطريق."
                    : "انتهت رحلة {$busRoute->name}."],
                ['bus_route_id' => $busRoute->id, 'student_id' => $student->id]);
        }
        // A finished trip with children still on board is something the nurse must know.
        $onBoard = $started ? [] : $this->stillOnBoard($busRoute);
        if (! $started) {
            if ($onBoard !== []) {
                Notify::send(Access::nurses($busRoute->school_id), 'bus_children_on_board',
                    ['Children still on the bus', "{$busRoute->name} finished with children not dropped off: ".implode(', ', $onBoard)],
                    ['أطفال ما زالوا في الحافلة', "انتهت رحلة {$busRoute->name} وما زال فيها: ".implode('، ', $onBoard)],
                    ['bus_route_id' => $busRoute->id]);
            }
        }

        return (new BusRouteResource($busRoute->load('driver')))->additional(['still_on_board' => $onBoard]);
    }

    /** Names of students who boarded today but have no drop-off or handover after it. */
    private function stillOnBoard(BusRoute $route): array
    {
        $names = [];
        foreach ($route->students as $student) {
            $last = $route->events()->where('student_id', $student->id)->whereDate('occurred_at', today())->latest('occurred_at')->latest('id')->first();
            if ($last && $last->status === 'boarded') {
                $names[] = $student->name;
            }
        }

        return $names;
    }

    /// POST /api/bus-routes/{bus_route}/events {student_id, type, status, stop_name?} — driver.
    public function events(Request $request, BusRoute $busRoute)
    {
        $user = $request->user();
        abort_unless($busRoute->driver_id === $user->id, 404);
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'type' => ['required', 'in:boarding,deboarding'],
            'status' => ['required', 'in:boarded,deboarded,absent'],
            'stop_name' => ['nullable', 'string', 'max:255'],
        ]);
        $student = $busRoute->students()->whereKey($data['student_id'])->first();
        abort_if($student === null, 422, 'This student is not on this route.');

        $event = $busRoute->events()->create([
            'student_id' => $student->id,
            'type' => $data['type'],
            'status' => $data['status'],
            'stop_name' => $data['stop_name'] ?? $student->pivot->stop_name,
            'occurred_at' => now(),
            'parent_notified' => true,
        ]);
        Audit::record($user, 'bus.'.$data['status'], $event);

        $time = now()->timezone(config('app.timezone'))->format('H:i');
        $stop = $event->stop_name ?? '';
        [$en, $ar] = match ($data['status']) {
            'boarded' => ["{$student->name} got on {$busRoute->name} at {$time} {$stop}.", "صعد {$student->name} إلى {$busRoute->name} الساعة {$time} {$stop}."],
            'deboarded' => ["{$student->name} got off {$busRoute->name} at {$time} {$stop}.", "نزل {$student->name} من {$busRoute->name} الساعة {$time} {$stop}."],
            default => ["{$student->name} was not at the bus stop ({$busRoute->name}, {$time}).", "لم يكن {$student->name} في موقف الحافلة ({$busRoute->name}، {$time})."],
        };
        Notify::send(Access::guardians($student), 'bus_'.$data['status'], ['School bus', $en], ['الحافلة المدرسية', $ar],
            ['bus_route_id' => $busRoute->id, 'student_id' => $student->id, 'event_id' => $event->id]);

        return (new BusBoardingEventResource($event->load('student')))->response()->setStatusCode(201);
    }

    private function tellDriver(BusRoute $route, ?int $previousDriverId): void
    {
        if ($route->driver_id && $route->driver_id !== $previousDriverId) {
            Notify::send(User::find($route->driver_id), 'bus_route_assigned',
                ['New route', "You now drive {$route->name}."],
                ['مسار جديد', "تم تكليفك بقيادة {$route->name}."],
                ['bus_route_id' => $route->id]);
        }
    }
}
