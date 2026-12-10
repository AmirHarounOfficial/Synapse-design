<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\SchoolResource;
use App\Support\Audit;
use Illuminate\Http\Request;

/** The user's own school; the nurse keeps its details (the principal did in the Saudi version). */
class SchoolController extends Controller
{
    public function show(Request $request)
    {
        return new SchoolResource($request->user()->school);
    }

    public function update(Request $request)
    {
        $school = $request->user()->school;
        $school->update($request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'name_ar' => ['nullable', 'string', 'max:255'],
            'region' => ['nullable', 'string', 'max:64'],
            'address' => ['nullable', 'string', 'max:500'],
            'phone' => ['nullable', 'string', 'max:32'],
            'logo_url' => ['nullable', 'string', 'max:2048'],
            'ramadan_mode' => ['boolean'],
        ]));
        Audit::record($request->user(), 'school.updated', $school);

        return new SchoolResource($school);
    }
}
