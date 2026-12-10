<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ActivityRestriction;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * Health-based limits on what a student may do (no sport for two weeks, stay
 * indoors, a diet). The nurse sets them; the parents see and acknowledge them.
 */
class ActivityRestrictionController extends Controller
{
    private function present(ActivityRestriction $r): array
    {
        return [
            'id' => $r->id,
            'student_id' => $r->student_id,
            'student_name' => $r->student?->name,
            'student_name_ar' => $r->student?->name_ar,
            'type' => $r->type,
            'reason' => $r->reason,
            'starts_on' => $r->starts_on?->toDateString(),
            'ends_on' => $r->ends_on?->toDateString(),
            'active' => $r->active && ($r->ends_on === null || ! $r->ends_on->isPast() || $r->ends_on->isToday()),
            'parent_acknowledged_at' => $r->parent_acknowledged_at?->toIso8601String(),
            'created_at' => $r->created_at?->toIso8601String(),
        ];
    }

    /// GET /api/activity-restrictions?student_id=&active=1
    public function index(Request $request)
    {
        $query = Access::scope(ActivityRestriction::query(), $request->user())->with('student');
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->boolean('active')) {
            $query->where('active', true)->where(fn ($q) => $q->whereNull('ends_on')->orWhereDate('ends_on', '>=', today()));
        }

        return response()->json(['data' => $query->latest('starts_on')->limit(200)->get()->map(fn ($r) => $this->present($r))]);
    }

    private function rules(bool $creating): array
    {
        $req = $creating ? 'required' : 'sometimes';

        return [
            'type' => [$req, 'in:sport,outdoor,diet,other'],
            'reason' => [$req, 'string', 'max:1000'],
            'starts_on' => [$req, 'date'],
            'ends_on' => ['nullable', 'date', 'after_or_equal:starts_on'],
            'active' => ['boolean'],
        ];
    }

    /// POST /api/activity-restrictions — nurse.
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate(['student_id' => ['required', 'integer']] + $this->rules(true));
        $student = Access::student($user, $data['student_id']);
        $restriction = ActivityRestriction::create($data + ['created_by' => $user->id, 'active' => true])->load('student');
        Audit::record($user, 'activity_restriction.created', $restriction);

        $until = $restriction->ends_on ? ' until '.$restriction->ends_on->toDateString() : '';
        $untilAr = $restriction->ends_on ? ' حتى '.$restriction->ends_on->toDateString() : '';
        Notify::send(Access::guardians($student), 'activity_restriction',
            ['Activity restriction', "{$student->name}: {$restriction->reason}{$until}."],
            ['تقييد النشاط', "{$student->name}: {$restriction->reason}{$untilAr}."],
            ['activity_restriction_id' => $restriction->id, 'student_id' => $student->id]);

        return response()->json(['data' => $this->present($restriction)], 201);
    }

    /// PATCH /api/activity-restrictions/{restriction} — nurse (set active=false to end it).
    public function update(Request $request, ActivityRestriction $restriction)
    {
        Access::student($request->user(), $restriction->student_id);
        $restriction->update($request->validate($this->rules(false)));
        Audit::record($request->user(), 'activity_restriction.updated', $restriction);

        return response()->json(['data' => $this->present($restriction->load('student'))]);
    }

    /// POST /api/activity-restrictions/{restriction}/acknowledge — parent.
    public function acknowledge(Request $request, ActivityRestriction $restriction)
    {
        abort_unless(Access::isGuardian($request->user(), $restriction->student_id), 404);
        $restriction->update(['parent_acknowledged_at' => now()]);

        return response()->json(['data' => $this->present($restriction->load('student'))]);
    }
}
