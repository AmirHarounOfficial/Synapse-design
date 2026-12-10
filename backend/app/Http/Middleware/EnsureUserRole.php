<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * `role:nurse,parent` — allow only the listed roles. There is no role that
 * passes every check: every action belongs to nurse, parent or bus driver.
 */
class EnsureUserRole
{
    public function handle(Request $request, Closure $next, string ...$roles): Response
    {
        $user = $request->user();

        if ($user === null) {
            return response()->json(['message' => 'Unauthenticated.'], 401);
        }

        if ($user->is_active === false) {
            return response()->json(['message' => 'This account is not active.'], 403);
        }

        if (! in_array($user->role?->value, $roles, true)) {
            return response()->json(['message' => 'This action is unauthorized for your role.'], 403);
        }

        return $next($request);
    }
}
