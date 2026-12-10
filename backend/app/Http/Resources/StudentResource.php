<?php

namespace App\Http\Resources;

use App\Enums\Role;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * A student as the requesting role may see it. Bus drivers get only what they
 * need on the road: name, grade, photo, allergies and their stop.
 */
class StudentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $role = $request->user()?->role;
        $driver = $role === Role::BusDriver;

        return [
            'id' => $this->id,
            'school_id' => $this->school_id,
            'name' => $this->name,
            'name_ar' => $this->name_ar,
            'grade' => $this->grade,
            'section' => $this->section,
            'national_id' => $this->when(! $driver, $this->national_id),
            'date_of_birth' => $this->when(! $driver, fn () => $this->date_of_birth?->toDateString()),
            'gender' => $this->gender,
            'photo_url' => $this->photo_url,
            'blood_type' => $this->when(! $driver, $this->blood_type),
            'curriculum' => $this->when(! $driver, $this->curriculum),
            'medical_summary' => $this->when(! $driver, $this->medical_summary),
            'profile_active' => $this->profile_active,
            // Drivers get only severe and life-threatening allergies (no notes), so they
            // can act and call 911 if a child reacts on the bus.
            'allergens' => $this->whenLoaded('allergens', fn () => $this->allergens
                ->filter(fn ($a) => ! $driver || in_array($a->severity, ['severe', 'life_threatening'], true))
                ->values()
                ->map(fn ($a) => [
                    'id' => $a->id,
                    'allergen' => $a->allergen,
                    'allergen_ar' => $a->allergen_ar,
                    'severity' => $a->severity,
                    'notes' => $driver ? null : $a->notes,
                ])),
            'guardians' => $this->when(
                $role === Role::Nurse && $this->relationLoaded('guardians'),
                fn () => $this->guardians->map(fn ($g) => [
                    'id' => $g->id,
                    'name' => $g->name,
                    'phone' => $g->phone,
                    'email' => $g->email,
                    'relationship' => $g->pivot->relationship,
                    'is_primary' => (bool) $g->pivot->is_primary,
                ]),
            ),
            'authorized_persons' => $this->when(
                ! $driver && $this->relationLoaded('authorizedPersons'),
                fn () => AuthorizedPersonResource::collection($this->authorizedPersons),
            ),
            'stop_name' => $this->whenPivotLoaded('bus_route_student', fn () => $this->pivot->stop_name),
            'stop_order' => $this->whenPivotLoaded('bus_route_student', fn () => $this->pivot->stop_order),
        ];
    }
}
