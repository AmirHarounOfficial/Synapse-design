<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class BusRoute extends Model
{
    protected $fillable = [
        'school_id', 'name', 'driver_id', 'bus_number', 'period', 'status',
    ];

    public function school(): BelongsTo
    {
        return $this->belongsTo(School::class);
    }

    public function driver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'driver_id');
    }

    public function students(): BelongsToMany
    {
        return $this->belongsToMany(Student::class, 'bus_route_student')
            ->withPivot(['stop_name', 'stop_order'])
            ->withTimestamps()
            ->orderByPivot('stop_order');
    }

    public function events(): HasMany
    {
        return $this->hasMany(BusBoardingEvent::class);
    }
}
