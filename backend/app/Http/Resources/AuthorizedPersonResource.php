<?php

namespace App\Http\Resources;

use App\Enums\Role;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** A person allowed to collect a student. Only the parent sees the QR token. */
class AuthorizedPersonResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'student_id' => $this->student_id,
            'name' => $this->name,
            'relationship' => $this->relationship,
            'phone' => $this->phone,
            'national_id' => $this->national_id,
            'photo_url' => $this->photo_url,
            'qr_token' => $this->when($request->user()?->role === Role::Parent, $this->qr_token),
            'is_active' => $this->is_active,
        ];
    }
}
