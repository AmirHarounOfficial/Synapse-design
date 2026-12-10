<?php

namespace App\Support;

use App\Models\AppNotification;
use App\Models\User;

/**
 * Creates in-app notifications. Each recipient gets the text in their own
 * language (users.locale, 'ar' or 'en'). The sender is never notified.
 */
final class Notify
{
    /**
     * @param  iterable<User>|User  $users
     * @param  array{0:string,1:string}  $en  [title, body]
     * @param  array{0:string,1:string}  $ar  [title, body]
     */
    public static function send(iterable|User|null $users, string $type, array $en, array $ar, array $data = [], ?User $except = null): void
    {
        if ($users === null) {
            return;
        }
        $users = $users instanceof User ? [$users] : $users;
        $seen = [];

        foreach ($users as $user) {
            if (isset($seen[$user->id]) || ($except !== null && $user->id === $except->id)) {
                continue;
            }
            $seen[$user->id] = true;
            [$title, $body] = $user->locale === 'ar' ? $ar : $en;

            AppNotification::create([
                'user_id' => $user->id,
                'type' => $type,
                'title' => $title,
                'body' => $body,
                'data' => $data,
            ]);
        }
    }
}
