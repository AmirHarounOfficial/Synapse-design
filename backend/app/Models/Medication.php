<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Medication extends Model
{
    protected $fillable = [
        'student_id', 'name', 'name_ar', 'dosage', 'route', 'instructions',
        'status', 'prescribed_by', 'requires_physician', 'approved_by', 'approved_at',
        'supply_count', 'low_supply_threshold', 'start_date', 'end_date', 'is_halal_sensitive',
        'created_by', 'parent_authorized_by', 'parent_authorized_at', 'prescription_document_id',
        'declined_reason', 'suspended_by', 'suspended_at', 'suspended_reason',
    ];

    protected function casts(): array
    {
        return [
            'requires_physician' => 'boolean',
            'is_halal_sensitive' => 'boolean',
            'approved_at' => 'datetime',
            'parent_authorized_at' => 'datetime',
            'suspended_at' => 'datetime',
            'start_date' => 'date',
            'end_date' => 'date',
        ];
    }

    public function student(): BelongsTo
    {
        return $this->belongsTo(Student::class);
    }

    public function approver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'approved_by');
    }

    public function prescription(): BelongsTo
    {
        return $this->belongsTo(Document::class, 'prescription_document_id');
    }

    /** Who must act next: 'parent' (authorise), 'nurse' (check prescription) or null. */
    public function awaiting(): ?string
    {
        if ($this->status !== 'pending') {
            return null;
        }

        return $this->parent_authorized_at === null ? 'parent' : 'nurse';
    }

    public function canBeGiven(): bool
    {
        return in_array($this->status, ['approved', 'active'], true) && $this->parent_authorized_at !== null;
    }

    public function doses(): HasMany
    {
        return $this->hasMany(MedicationDose::class);
    }

    public function administrations(): HasMany
    {
        return $this->hasMany(DoseAdministration::class);
    }
}
