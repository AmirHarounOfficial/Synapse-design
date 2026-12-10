<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'name_ar' => $this->name_ar,
            'email' => $this->email,
            'role' => $this->role?->value,
            'school_id' => $this->school_id,
            'phone' => $this->phone,
            'title' => $this->title,
            'avatar_url' => $this->avatar_url,
            'license_number' => $this->license_number,
            'license_authority' => $this->license_authority,
            'license_expiry' => $this->license_expiry?->toDateString(),
            'is_active' => $this->is_active,
            'locale' => $this->locale,
            'privacy_accepted_at' => $this->privacy_accepted_at?->toIso8601String(),
            'privacy_version' => $this->privacy_version,
            'school' => new SchoolResource($this->whenLoaded('school')),
            'children' => $this->whenLoaded('children', fn () => $this->children->map(fn ($s) => [
                'id' => $s->id,
                'name' => $s->name,
                'name_ar' => $s->name_ar,
                'grade' => $s->grade,
                'section' => $s->section,
                'photo_url' => $s->photo_url,
                'relationship' => $s->pivot->relationship,
            ])),
        ];
    }
}
