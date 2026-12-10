<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PickupResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'student_id' => $this->student_id,
            'authorized_person_id' => $this->authorized_person_id,
            'handled_by' => $this->handled_by,
            'method' => $this->method,
            // pending | verified | released | denied | no_show
            'status' => $this->status,
            // gate | bus_stop
            'location' => $this->location,
            'bus_route_id' => $this->bus_route_id,
            'stop_name' => $this->stop_name,
            'released_at' => $this->released_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'notes' => $this->notes,
            'student' => new StudentResource($this->whenLoaded('student')),
            'authorized_person' => $this->whenLoaded('authorizedPerson', fn () => $this->authorizedPerson
                ? [
                    'id' => $this->authorizedPerson->id,
                    'name' => $this->authorizedPerson->name,
                    'relationship' => $this->authorizedPerson->relationship,
                    'phone' => $this->authorizedPerson->phone,
                    'photo_url' => $this->authorizedPerson->photo_url,
                    'is_active' => $this->authorizedPerson->is_active,
                ]
                : null),
            'handler_name' => $this->whenLoaded('handler', fn () => $this->handler?->name),
        ];
    }
}
