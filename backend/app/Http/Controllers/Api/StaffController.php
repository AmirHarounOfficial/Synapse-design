<?php

namespace App\Http\Controllers\Api;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Resources\StaffResource;
use App\Models\User;
use App\Support\Audit;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

/**
 * School accounts for nurses and bus drivers, kept by a nurse (the principal
 * did this in the Saudi version). Parents join by invitation instead
 * (ParentController). A new account gets a one-time password shown once.
 */
class StaffController extends Controller
{
    private function mine(Request $request, User $user): void
    {
        abort_unless($user->school_id === $request->user()->school_id && $user->role !== Role::Parent, 404);
    }

    /// GET /api/staff?role=nurse|bus_driver
    public function index(Request $request)
    {
        $query = User::query()->where('school_id', $request->user()->school_id)
            ->whereIn('role', Role::staffValues());
        if ($request->filled('role')) {
            $query->where('role', $request->string('role'));
        }

        return StaffResource::collection($query->orderBy('name')->paginate(50));
    }

    public function show(Request $request, User $user)
    {
        $this->mine($request, $user);

        return new StaffResource($user);
    }

    /// POST /api/staff {name, email, role: nurse|bus_driver, phone?, title?, license_number?}
    public function store(Request $request)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'name_ar' => ['nullable', 'string', 'max:255'],
            'email' => ['required', 'email', 'unique:users,email'],
            'role' => ['required', Rule::in(Role::staffValues())],
            'phone' => ['nullable', 'string', 'max:32'],
            'title' => ['nullable', 'string', 'max:255'],
            'license_number' => ['nullable', 'string', 'max:64'],
        ]);
        $password = Str::password(12, symbols: false);
        $user = User::create($data + [
            'school_id' => $request->user()->school_id,
            'password' => $password,
            'is_active' => true,
            'locale' => 'ar',
            'license_authority' => $data['role'] === Role::Nurse->value ? 'Jordan Nursing Council' : null,
        ]);
        Audit::record($request->user(), 'account.created', $user, ['role' => $user->role->value]);

        return (new StaffResource($user))->additional(['temporary_password' => $password])
            ->response()->setStatusCode(201);
    }

    /// PUT/PATCH /api/staff/{user}
    public function update(Request $request, User $user)
    {
        $this->mine($request, $user);
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'name_ar' => ['nullable', 'string', 'max:255'],
            'role' => ['sometimes', Rule::in(Role::staffValues())],
            'phone' => ['nullable', 'string', 'max:32'],
            'title' => ['nullable', 'string', 'max:255'],
            'license_number' => ['nullable', 'string', 'max:64'],
            'is_active' => ['boolean'],
        ]);
        $this->keepOneNurse($request, $user, $data);
        $user->update($data);
        Audit::record($request->user(), 'account.updated', $user);

        return new StaffResource($user);
    }

    /// POST /api/staff/{user}/deactivate
    public function deactivate(Request $request, User $user)
    {
        $this->mine($request, $user);
        $this->keepOneNurse($request, $user, ['is_active' => false]);
        $user->update(['is_active' => false]);
        $user->tokens()->delete();
        Audit::record($request->user(), 'account.deactivated', $user);

        return new StaffResource($user);
    }

    /// POST /api/staff/{user}/reset-password — returns a new one-time password.
    public function resetPassword(Request $request, User $user)
    {
        $this->mine($request, $user);
        $password = Str::password(12, symbols: false);
        $user->update(['password' => $password]);
        $user->tokens()->delete();
        Audit::record($request->user(), 'account.password_reset', $user);

        return (new StaffResource($user))->additional(['temporary_password' => $password]);
    }

    /** A school must always keep at least one active nurse, or nobody can run it. */
    private function keepOneNurse(Request $request, User $user, array $change): void
    {
        $losesNurse = $user->isNurse() && $user->is_active
            && ((array_key_exists('is_active', $change) && ! $change['is_active'])
                || (isset($change['role']) && $change['role'] !== Role::Nurse->value));
        if (! $losesNurse) {
            return;
        }
        $others = User::where('school_id', $user->school_id)->where('role', Role::Nurse->value)
            ->where('is_active', true)->whereKeyNot($user->id)->exists();
        abort_unless($others, 422, 'The school must keep at least one active nurse.');
    }
}
