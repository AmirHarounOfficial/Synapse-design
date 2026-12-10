<?php

namespace App\Http\Controllers\Api;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\ParentInvitation;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /// POST /api/auth/login — issue a Sanctum token for valid credentials.
    public function login(Request $request): JsonResponse
    {
        $credentials = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
        ]);

        $user = User::where('email', $credentials['email'])->first();

        if (! $user || ! Hash::check($credentials['password'], $user->password)) {
            throw ValidationException::withMessages(['email' => ['Invalid email or password.']]);
        }
        if (! $user->is_active) {
            throw ValidationException::withMessages(['email' => ['This account is not active. Contact the school nurse.']]);
        }

        $token = $user->createToken('schookeep-app')->plainTextToken;

        return response()->json(['token' => $token, 'user' => $this->present($user)]);
    }

    /// GET /api/auth/me — the signed-in user; a parent's children are included.
    public function me(Request $request): JsonResponse
    {
        return response()->json(['user' => $this->present($request->user())]);
    }

    /// PATCH /api/auth/me {name?, phone?, locale?}
    public function updateMe(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'phone' => ['nullable', 'string', 'max:32'],
            'locale' => ['sometimes', 'in:ar,en'],
        ]);
        $request->user()->update($data);

        return response()->json(['user' => $this->present($request->user())]);
    }

    /// POST /api/auth/privacy {version} — records that the user accepted the
    /// privacy notice (Jordan's Personal Data Protection Law asks for consent).
    public function acceptPrivacy(Request $request): JsonResponse
    {
        $data = $request->validate(['version' => ['required', 'string', 'max:32']]);
        $user = $request->user();
        $user->update(['privacy_accepted_at' => now(), 'privacy_version' => $data['version']]);
        \App\Support\Audit::record($user, 'privacy.accepted', $user);

        return response()->json(['user' => $this->present($user)]);
    }

    /// POST /api/auth/password {current_password, password, password_confirmation}
    public function changePassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'current_password' => ['required', 'current_password'],
            'password' => ['required', 'confirmed', Password::min(8)],
        ]);
        $user = $request->user();
        $user->update(['password' => $data['password']]);
        $user->tokens()->where('id', '!=', $user->currentAccessToken()->id)->delete();
        Audit::record($user, 'account.password_changed', $user);

        return response()->json(['message' => 'Password changed.']);
    }

    /// POST /api/auth/logout — revoke the current token.
    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['message' => 'Logged out.']);
    }

    /// POST /api/auth/invitations/verify {code} — public: what the code is for, before signing up.
    public function verifyInvitation(Request $request): JsonResponse
    {
        $invitation = $this->usableInvitation($request->validate(['code' => ['required', 'string', 'max:16']])['code']);

        return response()->json([
            'school_name' => $invitation->school->name,
            'school_name_ar' => $invitation->school->name_ar,
            'student_first_name' => strtok($invitation->student->name, ' '),
            'name' => $invitation->name,
            'email' => $invitation->email,
            'expires_at' => $invitation->expires_at->toIso8601String(),
        ]);
    }

    /**
     * POST /api/auth/invitations/accept {code, name, email, password, phone?}
     * Creates the parent account (or links the child to an existing parent
     * account when the email and password match) and signs the parent in.
     */
    public function acceptInvitation(Request $request): JsonResponse
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'max:16'],
            'name' => ['required', 'string', 'max:255'],
            'email' => ['required', 'email'],
            'password' => ['required', 'string', Password::min(8)],
            'phone' => ['nullable', 'string', 'max:32'],
            'locale' => ['sometimes', 'in:ar,en'],
        ]);
        $invitation = $this->usableInvitation($data['code']);

        $user = DB::transaction(function () use ($data, $invitation) {
            $user = User::where('email', $data['email'])->first();
            if ($user) {
                if (! $user->isParent() || $user->school_id !== $invitation->school_id || ! Hash::check($data['password'], $user->password)) {
                    throw ValidationException::withMessages(['email' => ['This email already has an account. Sign in with its password to add the child.']]);
                }
            } else {
                $user = User::create([
                    'name' => $data['name'],
                    'email' => $data['email'],
                    'password' => $data['password'],
                    'phone' => $data['phone'] ?? $invitation->phone,
                    'role' => Role::Parent->value,
                    'school_id' => $invitation->school_id,
                    'is_active' => true,
                    'locale' => $data['locale'] ?? 'ar',
                ]);
            }
            $isFirst = ! $invitation->student->guardians()->exists();
            $user->children()->syncWithoutDetaching([$invitation->student_id => [
                'relationship' => $invitation->relationship,
                'is_primary' => $isFirst,
                'can_pickup' => true,
            ]]);
            $invitation->update(['accepted_by' => $user->id, 'accepted_at' => now()]);

            return $user;
        });
        Audit::record($user, 'parent.joined', $invitation->student, ['invitation_id' => $invitation->id]);
        Notify::send(Access::nurses($invitation->school_id), 'parent_joined',
            ['Parent joined', "{$user->name} joined SchooKeep as a parent of {$invitation->student->name}."],
            ['انضم ولي أمر', "انضم {$user->name} إلى سكوكيب ولياً لأمر {$invitation->student->name}."],
            ['student_id' => $invitation->student_id]);

        return response()->json([
            'token' => $user->createToken('schookeep-app')->plainTextToken,
            'user' => $this->present($user->fresh()),
        ], 201);
    }

    private function usableInvitation(string $code): ParentInvitation
    {
        $invitation = ParentInvitation::where('code', strtoupper(trim($code)))->with(['school', 'student'])->first();
        if ($invitation === null || ! $invitation->isUsable()) {
            throw ValidationException::withMessages(['code' => ['This invitation code is not valid or has expired. Ask the school nurse for a new one.']]);
        }

        return $invitation;
    }

    private function present(User $user): UserResource
    {
        $user->load('school');
        if ($user->isParent()) {
            $user->load('children');
        }

        return new UserResource($user);
    }
}
