<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MedicationResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'student_id' => $this->student_id,
            'name' => $this->name,
            'name_ar' => $this->name_ar,
            'dosage' => $this->dosage,
            'route' => $this->route,
            'instructions' => $this->instructions,
            // pending | approved | active | declined | suspended
            'status' => $this->status,
            // While pending: who must act next — 'parent' (approve) or 'nurse' (check prescription).
            'awaiting' => $this->awaiting(),
            'can_be_given' => $this->canBeGiven(),
            'prescribed_by' => $this->prescribed_by,
            'created_by' => $this->created_by,
            'parent_authorized_by' => $this->parent_authorized_by,
            'parent_authorized_at' => $this->parent_authorized_at?->toIso8601String(),
            'prescription_document_id' => $this->prescription_document_id,
            'prescription' => new DocumentResource($this->whenLoaded('prescription')),
            'approved_by' => $this->approved_by,
            'approved_at' => $this->approved_at?->toIso8601String(),
            'declined_reason' => $this->declined_reason,
            'suspended_by' => $this->suspended_by,
            'suspended_at' => $this->suspended_at?->toIso8601String(),
            'suspended_reason' => $this->suspended_reason,
            'supply_count' => $this->supply_count,
            'low_supply_threshold' => $this->low_supply_threshold,
            'start_date' => $this->start_date?->toDateString(),
            'end_date' => $this->end_date?->toDateString(),
            'doses' => MedicationDoseResource::collection($this->whenLoaded('doses')),
            'administrations' => DoseAdministrationResource::collection($this->whenLoaded('administrations')),
        ];
    }
}
