<?php

namespace App\Http\Controllers\Api;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Models\ParentInvitation;
use App\Models\Student;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

/**
 * Parent accounts, kept by the nurse. A parent joins with an invitation code
 * the nurse creates for one child (the secretary handed these out in the
 * Saudi version). The code works once and for 14 days.
 */
class ParentController extends Controller
{
    /// GET /api/parents?q=
    public function index(Request $request)
    {
        $query = User::where('school_id', $request->user()->school_id)
            ->where('role', Role::Parent->value)->with('children');
        if ($request->filled('q')) {
            $q = $request->string('q');
            $query->where(fn ($w) => $w->where('name', 'like', "%{$q}%")->orWhere('phone', 'like', "%{$q}%")
                ->orWhere('email', 'like', "%{$q}%"));
        }

        return response()->json($query->orderBy('name')->paginate(50)->through(fn (User $u) => [
            'id' => $u->id,
            'name' => $u->name,
            'email' => $u->email,
            'phone' => $u->phone,
            'is_active' => $u->is_active,
            'children' => $u->children->map(fn (Student $s) => [
                'id' => $s->id, 'name' => $s->name, 'grade' => $s->grade, 'relationship' => $s->pivot->relationship,
            ]),
        ]));
    }

    /// POST /api/parents/{user}/deactivate
    public function deactivate(Request $request, User $user)
    {
        abort_unless($user->school_id === $request->user()->school_id && $user->isParent(), 404);
        $user->update(['is_active' => false]);
        $user->tokens()->delete();
        Audit::record($request->user(), 'account.deactivated', $user);

        return response()->json(['message' => 'Parent account deactivated.']);
    }

    /// POST /api/parents/{user}/reset-password — the nurse gives a parent who
    /// forgot their password a one-time password (there is no office in Jordan).
    public function resetPassword(Request $request, User $user)
    {
        abort_unless($user->school_id === $request->user()->school_id && $user->isParent(), 404);
        $password = Str::password(12, symbols: false);
        $user->update(['password' => $password]);
        $user->tokens()->delete();
        Audit::record($request->user(), 'account.password_reset', $user);

        return response()->json(['message' => 'Temporary password created.', 'temporary_password' => $password]);
    }

    private function presentInvitation(ParentInvitation $i): array
    {
        return [
            'id' => $i->id,
            'code' => $i->code,
            'student_id' => $i->student_id,
            'student_name' => $i->student?->name,
            'name' => $i->name,
            'phone' => $i->phone,
            'email' => $i->email,
            'relationship' => $i->relationship,
            'accepted_at' => $i->accepted_at?->toIso8601String(),
            'expires_at' => $i->expires_at->toIso8601String(),
            'status' => $i->accepted_at ? 'accepted' : ($i->expires_at->isPast() ? 'expired' : 'pending'),
        ];
    }

    /// GET /api/parent-invitations?student_id=
    public function invitations(Request $request)
    {
        $query = ParentInvitation::where('school_id', $request->user()->school_id)->with('student');
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }

        return response()->json(['data' => $query->latest()->limit(200)->get()->map(fn ($i) => $this->presentInvitation($i))]);
    }

    /// POST /api/parent-invitations {student_id, name, phone?, email?, relationship?}
    public function invite(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'student_id' => ['required', 'integer'],
            'name' => ['required', 'string', 'max:255'],
            'phone' => ['nullable', 'string', 'max:32'],
            'email' => ['nullable', 'email'],
            'relationship' => ['nullable', 'in:father,mother,guardian,other'],
        ]);
        $student = Access::student($user, $data['student_id']);
        do {
            $code = strtoupper(Str::random(8));
        } while (ParentInvitation::where('code', $code)->exists());

        $invitation = ParentInvitation::create($data + [
            'school_id' => $student->school_id,
            'code' => $code,
            'invited_by' => $user->id,
            'expires_at' => now()->addDays(14),
        ])->load('student');
        Audit::record($user, 'parent.invited', $invitation, ['student_id' => $student->id]);

        return response()->json(['data' => $this->presentInvitation($invitation)], 201);
    }

    /// DELETE /api/parent-invitations/{invitation}
    public function revoke(Request $request, ParentInvitation $invitation)
    {
        abort_unless($invitation->school_id === $request->user()->school_id, 404);
        abort_if($invitation->accepted_at !== null, 409, 'This invitation was already used.');
        $invitation->delete();

        return response()->noContent();
    }
}
