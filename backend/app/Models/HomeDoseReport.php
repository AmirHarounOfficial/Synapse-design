<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class HomeDoseReport extends Model
{
    protected $fillable = [
        'student_id', 'medication_id', 'reported_by', 'medication_name', 'dosage',
        'given_at', 'notes', 'acknowledged_by', 'acknowledged_at',
    ];

    protected function casts(): array
    {
        return ['given_at' => 'datetime', 'acknowledged_at' => 'datetime'];
    }

    public function student(): BelongsTo
    {
        return $this->belongsTo(Student::class);
    }

    public function medication(): BelongsTo
    {
        return $this->belongsTo(Medication::class);
    }
}
