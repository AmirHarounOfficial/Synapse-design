<?php

namespace App\Models;

use App\Enums\Role;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, Notifiable, HasApiTokens;

    protected $fillable = [
        'name',
        'name_ar',
        'email',
        'password',
        'role',
        'school_id',
        'phone',
        'title',
        'avatar_url',
        'license_number',
        'license_authority',
        'license_expiry',
        'is_active',
        'locale',
        'privacy_accepted_at',
        'privacy_version',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'role' => Role::class,
            'license_expiry' => 'date',
            'is_active' => 'boolean',
            'privacy_accepted_at' => 'datetime',
        ];
    }

    public function school(): BelongsTo
    {
        return $this->belongsTo(School::class);
    }

    /** The children of a parent account. */
    public function children(): BelongsToMany
    {
        return $this->belongsToMany(Student::class, 'student_guardian')
            ->withPivot(['relationship', 'is_primary', 'can_pickup'])
            ->withTimestamps();
    }

    /** The bus routes a driver drives. */
    public function drivenRoutes(): HasMany
    {
        return $this->hasMany(BusRoute::class, 'driver_id');
    }

    public function isNurse(): bool
    {
        return $this->role === Role::Nurse;
    }

    public function isParent(): bool
    {
        return $this->role === Role::Parent;
    }

    public function isDriver(): bool
    {
        return $this->role === Role::BusDriver;
    }

    public function hasRole(Role|string $role): bool
    {
        $value = $role instanceof Role ? $role->value : $role;

        return $this->role?->value === $value;
    }
}
