<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class BusRouteResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'school_id' => $this->school_id,
            'name' => $this->name,
            'driver_id' => $this->driver_id,
            'driver_name' => $this->whenLoaded('driver', fn () => $this->driver?->name),
            'driver_phone' => $this->whenLoaded('driver', fn () => $this->driver?->phone),
            'bus_number' => $this->bus_number,
            'period' => $this->period,
            // scheduled | in_progress | completed
            'status' => $this->status,
            'students_count' => $this->whenCounted('students'),
            'students' => StudentResource::collection($this->whenLoaded('students')),
            'events' => BusBoardingEventResource::collection($this->whenLoaded('events')),
        ];
    }
}
