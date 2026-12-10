<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\BusRoute;
use App\Models\EarlyDismissal;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * Sending a student home early (the teacher and front office did this in the
 * Saudi version). The nurse decides; the parents acknowledge; when the child
 * goes by bus, the driver of that route is told and acknowledges too.
 */
class EarlyDismissalController extends Controller
{
    private function present(EarlyDismissal $d): array
    {
        return [
            'id' => $d->id,
            'student_id' => $d->student_id,
            'student_name' => $d->student?->name,
            'student_name_ar' => $d->student?->name_ar,
            'reason' => $d->reason,
            'dismiss_at' => $d->dismiss_at?->toIso8601String(),
            'pickup_method' => $d->pickup_method,
            'bus_route_id' => $d->bus_route_id,
            'bus_route_name' => $d->busRoute?->name,
            'status' => $d->status,
            'parent_acknowledged_at' => $d->parent_acknowledged_at?->toIso8601String(),
            'driver_acknowledged_at' => $d->driver_acknowledged_at?->toIso8601String(),
            'completed_at' => $d->completed_at?->toIso8601String(),
            'created_at' => $d->created_at?->toIso8601String(),
        ];
    }

    /// GET /api/early-dismissals?status=&date=
    public function index(Request $request)
    {
        $user = $request->user();
        $query = Access::scope(EarlyDismissal::query(), $user)->with(['student', 'busRoute']);
        if ($user->isDriver()) {
            $query->whereIn('bus_route_id', $user->drivenRoutes()->select('id'));
        }
        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }
        if ($request->filled('date')) {
            $query->whereDate('dismiss_at', $request->string('date'));
        }

        return response()->json(['data' => $query->latest('dismiss_at')->limit(100)->get()->map(fn ($d) => $this->present($d))]);
    }

    /// POST /api/early-dismissals {student_id, reason, dismiss_at, pickup_method, bus_route_id?} — nurse.
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'reason' => ['required', 'string', 'max:1000'],
            'dismiss_at' => ['required', 'date'],
            'pickup_method' => ['required', 'in:parent,authorized_person,bus'],
            'bus_route_id' => ['required_if:pickup_method,bus', 'nullable', 'integer',
                Rule::exists('bus_routes', 'id')->where('school_id', $user->school_id)],
        ]);
        $student = Access::student($user, $data['student_id']);
        if ($data['pickup_method'] === 'bus') {
            abort_unless(BusRoute::whereKey($data['bus_route_id'])->whereHas('students', fn ($q) => $q->where('students.id', $student->id))->exists(),
                422, 'This student is not on that bus route.');
        } else {
            $data['bus_route_id'] = null;
        }

        $dismissal = EarlyDismissal::create($data + [
            'school_id' => $student->school_id,
            'requested_by' => $user->id,
            'status' => 'pending',
        ])->load(['student', 'busRoute']);
        Audit::record($user, 'early_dismissal.created', $dismissal);

        $time = $dismissal->dismiss_at->timezone(config('app.timezone'))->format('H:i');
        $how = ['parent' => ['Please come to the school gate.', 'يرجى الحضور إلى بوابة المدرسة.'],
            'authorized_person' => ['Please send an authorised person with their QR code.', 'يرجى إرسال شخص مفوض مع رمز QR الخاص به.'],
            'bus' => ["{$student->name} will go home on {$dismissal->busRoute?->name}.", "سيعود {$student->name} إلى المنزل في {$dismissal->busRoute?->name}."]][$data['pickup_method']];
        Notify::send(Access::guardians($student), 'early_dismissal',
            ['Early dismissal', "{$student->name} will leave school at {$time}: {$dismissal->reason}. {$how[0]}"],
            ['انصراف مبكر', "سيغادر {$student->name} المدرسة الساعة {$time}: {$dismissal->reason}. {$how[1]}"],
            ['early_dismissal_id' => $dismissal->id, 'student_id' => $student->id]);
        if ($dismissal->busRoute?->driver_id) {
            Notify::send($dismissal->busRoute->driver, 'early_dismissal',
                ['Early dismissal on your route', "{$student->name} leaves at {$time} on your bus."],
                ['انصراف مبكر على مسارك', "سيغادر {$student->name} الساعة {$time} في حافلتك."],
                ['early_dismissal_id' => $dismissal->id, 'student_id' => $student->id]);
        }

        return response()->json(['data' => $this->present($dismissal)], 201);
    }

    /// POST /api/early-dismissals/{dismissal}/acknowledge — parent of the child, or the route's driver.
    public function acknowledge(Request $request, EarlyDismissal $dismissal)
    {
        $user = $request->user();
        if ($user->isParent()) {
            abort_unless(Access::isGuardian($user, $dismissal->student_id), 404);
            $dismissal->update(['parent_acknowledged_at' => now(), 'status' => $dismissal->status === 'pending' ? 'acknowledged' : $dismissal->status]);
        } else {
            abort_unless($dismissal->busRoute?->driver_id === $user->id, 404);
            $dismissal->update(['driver_acknowledged_at' => now()]);
        }
        Audit::record($user, 'early_dismissal.acknowledged', $dismissal);
        $dismissal->load(['student', 'busRoute']);
        Notify::send(Access::nurses($dismissal->school_id), 'early_dismissal_acknowledged',
            ['Early dismissal seen', "{$user->name} saw the early dismissal of {$dismissal->student->name}."],
            ['تم الاطلاع على الانصراف المبكر', "اطلع {$user->name} على الانصراف المبكر لـ {$dismissal->student->name}."],
            ['early_dismissal_id' => $dismissal->id, 'student_id' => $dismissal->student_id]);

        return response()->json(['data' => $this->present($dismissal)]);
    }

    /// POST /api/early-dismissals/{dismissal}/complete|cancel — nurse.
    public function complete(Request $request, EarlyDismissal $dismissal)
    {
        return $this->close($request, $dismissal, 'completed');
    }

    public function cancel(Request $request, EarlyDismissal $dismissal)
    {
        return $this->close($request, $dismissal, 'cancelled');
    }

    private function close(Request $request, EarlyDismissal $dismissal, string $status)
    {
        Access::student($request->user(), $dismissal->student_id);
        abort_if(in_array($dismissal->status, ['completed', 'cancelled'], true), 409, 'This early dismissal is already closed.');
        $dismissal->update(['status' => $status, 'completed_at' => $status === 'completed' ? now() : null]);
        Audit::record($request->user(), 'early_dismissal.'.$status, $dismissal);
        $dismissal->load(['student', 'busRoute']);
        if ($status === 'cancelled') {
            $to = Access::guardians($dismissal->student);
            if ($dismissal->busRoute?->driver) {
                $to->push($dismissal->busRoute->driver);
            }
            Notify::send($to, 'early_dismissal_cancelled',
                ['Early dismissal cancelled', "{$dismissal->student->name} stays at school until the normal time."],
                ['إلغاء الانصراف المبكر', "سيبقى {$dismissal->student->name} في المدرسة حتى الموعد المعتاد."],
                ['early_dismissal_id' => $dismissal->id, 'student_id' => $dismissal->student_id]);
        }

        return response()->json(['data' => $this->present($dismissal)]);
    }
}
