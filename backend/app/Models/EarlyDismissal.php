<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class EarlyDismissal extends Model
{
    protected $fillable = [
        'school_id', 'student_id', 'requested_by', 'reason', 'dismiss_at', 'pickup_method',
        'bus_route_id', 'status', 'parent_acknowledged_at', 'driver_acknowledged_at', 'completed_at',
    ];

    protected function casts(): array
    {
        return [
            'dismiss_at' => 'datetime',
            'parent_acknowledged_at' => 'datetime',
            'driver_acknowledged_at' => 'datetime',
            'completed_at' => 'datetime',
        ];
    }

    public function student(): BelongsTo
    {
        return $this->belongsTo(Student::class);
    }

    public function busRoute(): BelongsTo
    {
        return $this->belongsTo(BusRoute::class);
    }
}
