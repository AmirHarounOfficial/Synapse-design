<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\StudentResource;
use App\Models\Student;
use App\Models\StudentAllergen;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;

/**
 * Student records. The nurse keeps them (the secretary and principal did this
 * in the Saudi version); parents see their own children, drivers their riders.
 */
class StudentController extends Controller
{
    /// GET /api/students?grade=&q=
    public function index(Request $request)
    {
        $query = Access::students($request->user())->with('allergens');

        if ($request->filled('grade')) {
            $query->where('grade', $request->string('grade'));
        }
        if ($request->filled('q')) {
            $q = $request->string('q');
            $query->where(fn ($w) => $w
                ->where('name', 'like', "%{$q}%")
                ->orWhere('name_ar', 'like', "%{$q}%")
                ->orWhere('national_id', 'like', "%{$q}%"));
        }

        return StudentResource::collection($query->orderBy('name')->paginate(50));
    }

    public function show(Request $request, Student $student)
    {
        Access::student($request->user(), $student);

        return new StudentResource($student->load(['allergens', 'guardians', 'authorizedPersons']));
    }

    private function rules(?Student $student = null): array
    {
        return [
            'name' => [$student ? 'sometimes' : 'required', 'string', 'max:255'],
            'name_ar' => ['nullable', 'string', 'max:255'],
            'grade' => ['nullable', 'string', 'max:32'],
            'section' => ['nullable', 'string', 'max:32'],
            'national_id' => ['nullable', 'digits:10', Rule::unique('students', 'national_id')->ignore($student?->id)],
            'date_of_birth' => ['nullable', 'date'],
            'gender' => ['nullable', 'in:male,female'],
            'blood_type' => ['nullable', 'string', 'max:4'],
            'curriculum' => ['nullable', 'string'],
            'medical_summary' => ['nullable', 'string'],
            'profile_active' => ['boolean'],
        ];
    }

    public function store(Request $request)
    {
        $data = $request->validate($this->rules());
        $data['school_id'] = $request->user()->school_id;
        $student = Student::create($data);
        Audit::record($request->user(), 'student.created', $student);

        return (new StudentResource($student))->response()->setStatusCode(201);
    }

    public function update(Request $request, Student $student)
    {
        Access::student($request->user(), $student);
        $student->update($request->validate($this->rules($student)));
        Audit::record($request->user(), 'student.updated', $student);

        return new StudentResource($student->load('allergens'));
    }

    public function destroy(Request $request, Student $student)
    {
        Access::student($request->user(), $student);
        Audit::record($request->user(), 'student.deleted', $student, ['name' => $student->name]);
        $student->delete();

        return response()->noContent();
    }

    /**
     * POST /api/students/import {students: [{name, name_ar?, grade?, section?, national_id?, ...}]}
     * Rows are checked one by one; valid rows are created, invalid rows are returned with errors.
     */
    public function import(Request $request)
    {
        $request->validate(['students' => ['required', 'array', 'min:1', 'max:1000']]);
        $user = $request->user();
        $created = [];
        $errors = [];
        $seenIds = [];

        DB::transaction(function () use ($request, $user, &$created, &$errors, &$seenIds) {
            foreach ($request->input('students') as $i => $row) {
                $validator = Validator::make(is_array($row) ? $row : [], $this->rules());
                $nid = is_array($row) ? ($row['national_id'] ?? null) : null;
                if ($nid && isset($seenIds[$nid])) {
                    $validator->after(fn ($v) => $v->errors()->add('national_id', 'Duplicate national ID in this file.'));
                }
                if ($validator->fails()) {
                    $errors[] = ['row' => $i + 1, 'errors' => $validator->errors()->toArray()];

                    continue;
                }
                if ($nid) {
                    $seenIds[$nid] = true;
                }
                $created[] = Student::create($validator->validated() + ['school_id' => $user->school_id])->id;
            }
        });

        Audit::record($user, 'student.imported', null, ['created' => count($created), 'failed' => count($errors)]);

        return response()->json([
            'created_count' => count($created),
            'failed_count' => count($errors),
            'created_ids' => $created,
            'errors' => $errors,
        ], count($created) > 0 ? 201 : 422);
    }

    /// POST /api/students/{student}/allergens {allergen, allergen_ar?, severity, notes?}
    public function addAllergen(Request $request, Student $student)
    {
        Access::student($request->user(), $student);
        $data = $request->validate([
            'allergen' => ['required', 'string', 'max:255'],
            'allergen_ar' => ['nullable', 'string', 'max:255'],
            'severity' => ['required', 'in:mild,moderate,severe,life_threatening'],
            'notes' => ['nullable', 'string', 'max:255'],
        ]);
        $student->allergens()->create($data);
        Audit::record($request->user(), 'student.allergen_added', $student, ['allergen' => $data['allergen']]);

        return new StudentResource($student->load('allergens'));
    }

    /// DELETE /api/allergens/{allergen}
    public function removeAllergen(Request $request, StudentAllergen $allergen)
    {
        $student = Access::student($request->user(), $allergen->student_id);
        Audit::record($request->user(), 'student.allergen_removed', $student, ['allergen' => $allergen->allergen]);
        $allergen->delete();

        return new StudentResource($student->load('allergens'));
    }

    /// DELETE /api/students/{student}/guardians/{user} — unlink a parent from a child.
    public function removeGuardian(Request $request, Student $student, User $user)
    {
        Access::student($request->user(), $student);
        $student->guardians()->detach($user->id);
        Audit::record($request->user(), 'student.guardian_removed', $student, ['parent_id' => $user->id]);

        return new StudentResource($student->load(['allergens', 'guardians']));
    }
}
