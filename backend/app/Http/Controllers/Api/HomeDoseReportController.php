<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\HomeDoseReport;
use App\Models\Medication;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * The parent tells the nurse about a dose given at home (so it is not doubled
 * at school); the nurse acknowledges it.
 */
class HomeDoseReportController extends Controller
{
    private function present(HomeDoseReport $r): array
    {
        return [
            'id' => $r->id,
            'student_id' => $r->student_id,
            'student_name' => $r->student?->name,
            'medication_id' => $r->medication_id,
            'medication_name' => $r->medication_name,
            'dosage' => $r->dosage,
            'given_at' => $r->given_at?->toIso8601String(),
            'notes' => $r->notes,
            'reported_by' => $r->reported_by,
            'acknowledged_by' => $r->acknowledged_by,
            'acknowledged_at' => $r->acknowledged_at?->toIso8601String(),
            'created_at' => $r->created_at?->toIso8601String(),
        ];
    }

    /// GET /api/home-dose-reports?student_id=&unacknowledged=1
    public function index(Request $request)
    {
        $query = Access::scope(HomeDoseReport::query(), $request->user())->with('student');
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }
        if ($request->boolean('unacknowledged')) {
            $query->whereNull('acknowledged_at');
        }

        return response()->json(['data' => $query->latest('given_at')->limit(100)->get()->map(fn ($r) => $this->present($r))]);
    }

    /// POST /api/home-dose-reports {student_id, medication_id?, medication_name?, dosage?, given_at, notes?} — parent.
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'medication_id' => ['nullable', 'integer', 'exists:medications,id'],
            'medication_name' => ['required_without:medication_id', 'nullable', 'string', 'max:255'],
            'dosage' => ['nullable', 'string', 'max:255'],
            'given_at' => ['required', 'date', 'before_or_equal:now'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);
        abort_unless(Access::isGuardian($user, $data['student_id']), 404);
        $medication = isset($data['medication_id']) ? Medication::find($data['medication_id']) : null;
        abort_if($medication && $medication->student_id !== (int) $data['student_id'], 422, 'This medication belongs to another student.');

        $report = HomeDoseReport::create([
            'student_id' => $data['student_id'],
            'medication_id' => $medication?->id,
            'reported_by' => $user->id,
            'medication_name' => $medication?->name ?? $data['medication_name'],
            'dosage' => $data['dosage'] ?? $medication?->dosage,
            'given_at' => $data['given_at'],
            'notes' => $data['notes'] ?? null,
        ])->load('student');
        Audit::record($user, 'home_dose.reported', $report);
        $time = $report->given_at->timezone(config('app.timezone'))->format('H:i');
        Notify::send(Access::nurses($report->student->school_id), 'home_dose_reported',
            ['Dose given at home', "{$report->student->name} had {$report->medication_name} at home at {$time}."],
            ['جرعة في المنزل', "تناول {$report->student->name} دواء {$report->medication_name} في المنزل الساعة {$time}."],
            ['home_dose_report_id' => $report->id, 'student_id' => $report->student_id]);

        return response()->json(['data' => $this->present($report)], 201);
    }

    /// POST /api/home-dose-reports/{report}/acknowledge — nurse.
    public function acknowledge(Request $request, HomeDoseReport $report)
    {
        Access::student($request->user(), $report->student_id);
        $report->update(['acknowledged_by' => $request->user()->id, 'acknowledged_at' => now()]);

        return response()->json(['data' => $this->present($report->load('student'))]);
    }
}
