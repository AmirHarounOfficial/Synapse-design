<?php

namespace App\Support;

use App\Models\AuditLog;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;

/** Records who did what, for the nurse's audit log and data-protection requests. */
final class Audit
{
    public static function record(User $user, string $action, ?Model $entity = null, array $meta = []): void
    {
        AuditLog::create([
            'school_id' => $user->school_id,
            'user_id' => $user->id,
            'action' => $action,
            'entity_type' => $entity ? class_basename($entity) : null,
            'entity_id' => $entity?->getKey() !== null ? (string) $entity->getKey() : null,
            'meta' => $meta ?: null,
            'ip' => request()?->ip(),
            'created_at' => now(),
        ]);
    }
}
