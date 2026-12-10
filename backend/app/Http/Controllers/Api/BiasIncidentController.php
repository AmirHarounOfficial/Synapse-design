<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\BiasIncidentResource;
use App\Models\BiasIncident;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * Concern reports: bullying, discrimination, a fight on the bus, a worry about
 * a child's wellbeing. Parents and bus drivers report; the nurse follows up
 * (the counselor did in the Saudi version). A reporter sees only their own reports.
 */
class BiasIncidentController extends Controller
{
    private function visible(User $user)
    {
        $query = BiasIncident::query();

        return $user->isNurse()
            ? $query->where('school_id', $user->school_id)
            : $query->where('reporter_id', $user->id);
    }

    /// GET /api/bias-incidents?status=&severity=&reporter_role=&student_id=&search=
    public function index(Request $request)
    {
        $query = $this->visible($request->user());

        if ($request->filled('status') && $request->string('status')->toString() !== 'all') {
            $query->where('status', $request->string('status'));
        }
        foreach (['severity', 'reporter_role'] as $field) {
            if ($request->filled($field)) {
                $query->where($field, $request->string($field));
            }
        }
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->filled('search')) {
            $search = $request->string('search');
            $query->where(fn ($q) => $q
                ->where('student_name', 'like', "%{$search}%")
                ->orWhere('reporter_name', 'like', "%{$search}%")
                ->orWhere('description', 'like', "%{$search}%"));
        }

        return BiasIncidentResource::collection($query->latest()->paginate(50));
    }

    public function show(Request $request, BiasIncident $biasIncident)
    {
        abort_unless($this->visible($request->user())->whereKey($biasIncident->id)->exists(), 404);

        return new BiasIncidentResource($biasIncident);
    }

    /// POST /api/bias-incidents — parent (about their child), driver (a rider), nurse (any student).
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'location' => ['required', 'in:classroom,hallway,playground,bus,bus_stop,online,outside_school,other'],
            'bus_route_number' => ['nullable', 'string', 'max:32'],
            'category' => ['required', 'string', 'max:64'],
            'severity' => ['required', 'in:low,medium,high,critical'],
            'description' => ['required', 'string', 'max:5000'],
            'immediate_action_taken' => ['nullable', 'string', 'max:2000'],
            'witnesses' => ['nullable', 'string', 'max:2000'],
        ]);
        $student = Access::student($user, $data['student_id']);

        $incident = BiasIncident::create($data + [
            'school_id' => $student->school_id,
            'student_name' => $student->name,
            'reporter_id' => $user->id,
            'reporter_role' => $user->role->value,
            'reporter_name' => $user->name,
            'status' => 'submitted',
        ]);
        Audit::record($user, 'concern.reported', $incident);
        $urgent = in_array($incident->severity, ['high', 'critical'], true);
        Notify::send(Access::nurses($student->school_id), 'concern_reported',
            [$urgent ? 'Urgent concern reported' : 'Concern reported', "{$user->name} reported a concern about {$student->name}."],
            [$urgent ? 'بلاغ عاجل' : 'بلاغ جديد', "قدّم {$user->name} بلاغاً بخصوص {$student->name}."],
            ['incident_id' => $incident->id, 'student_id' => $student->id], $user);

        return (new BiasIncidentResource($incident))->response()->setStatusCode(201);
    }

    /// PATCH /api/bias-incidents/{biasIncident}/status — nurse.
    public function updateStatus(Request $request, BiasIncident $biasIncident)
    {
        $user = $request->user();
        abort_unless($biasIncident->school_id === $user->school_id, 404);
        $validated = $request->validate([
            'status' => ['sometimes', 'in:submitted,under_review,action_plan_active,resolved'],
            'severity' => ['sometimes', 'in:low,medium,high,critical'],
            'counselor_notes' => ['nullable', 'string', 'max:5000'],
            'resolution_plan' => ['nullable', 'string', 'max:5000'],
        ]);
        if (($validated['status'] ?? null) === 'resolved' && ! $biasIncident->resolved_at) {
            $validated['resolved_at'] = now();
        }
        $statusChanged = isset($validated['status']) && $validated['status'] !== $biasIncident->status;
        $biasIncident->update($validated);
        Audit::record($user, 'concern.updated', $biasIncident, ['status' => $biasIncident->status]);

        if ($statusChanged && $biasIncident->reporter_id) {
            $labels = ['submitted' => ['received', 'تم الاستلام'], 'under_review' => ['being reviewed', 'قيد المراجعة'],
                'action_plan_active' => ['being acted on', 'قيد المتابعة'], 'resolved' => ['resolved', 'تم الحل']][$biasIncident->status];
            Notify::send(User::find($biasIncident->reporter_id), 'concern_updated',
                ['Your report', "Your report about {$biasIncident->student_name} is {$labels[0]}."],
                ['بلاغك', "بلاغك بخصوص {$biasIncident->student_name}: {$labels[1]}."],
                ['incident_id' => $biasIncident->id], $user);
        }

        return new BiasIncidentResource($biasIncident);
    }
}
