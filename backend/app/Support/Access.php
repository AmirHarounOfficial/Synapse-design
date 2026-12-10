<?php

namespace App\Support;

use App\Enums\Role;
use App\Models\BusRoute;
use App\Models\Student;
use App\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;

/**
 * Who may see which student. Every endpoint that returns or changes data about
 * a student goes through here:
 *  - a nurse sees every student of her school;
 *  - a parent sees only their own children;
 *  - a bus driver sees only the students on the routes they drive.
 */
final class Access
{
    /** Students the user may see. */
    public static function students(User $user): Builder
    {
        $query = Student::query();

        return match ($user->role) {
            Role::Nurse => $query->where('school_id', $user->school_id),
            Role::Parent => $query->whereHas('guardians', fn ($q) => $q->where('users.id', $user->id)),
            Role::BusDriver => $query->whereHas('busRoutes', fn ($q) => $q->where('driver_id', $user->id)),
            default => $query->whereRaw('1 = 0'),
        };
    }

    /** Limit a query on a table with a student column to the students the user may see. */
    public static function scope(Builder $query, User $user, string $column = 'student_id'): Builder
    {
        return $query->whereIn($column, self::students($user)->select('students.id'));
    }

    public static function canSee(User $user, Student|int $student): bool
    {
        $id = $student instanceof Student ? $student->id : $student;

        return self::students($user)->whereKey($id)->exists();
    }

    /** The student, or 404 when the user may not see it (its existence is not revealed). */
    public static function student(User $user, Student|int $student): Student
    {
        abort_unless(self::canSee($user, $student), 404, 'Student not found.');

        return $student instanceof Student ? $student : Student::findOrFail($student);
    }

    public static function isGuardian(User $user, Student|int $student): bool
    {
        $id = $student instanceof Student ? $student->id : $student;

        return $user->role === Role::Parent
            && $user->children()->whereKey($id)->exists();
    }

    /** Routes the user may see: nurse all of the school, driver their own, parent those of their children. */
    public static function routes(User $user): Builder
    {
        $query = BusRoute::query();

        return match ($user->role) {
            Role::Nurse => $query->where('school_id', $user->school_id),
            Role::BusDriver => $query->where('driver_id', $user->id),
            Role::Parent => $query->whereHas('students', fn ($q) => $q->whereIn(
                'students.id', $user->children()->select('students.id'),
            )),
            default => $query->whereRaw('1 = 0'),
        };
    }

    /** @return Collection<int, User> */
    public static function nurses(int $schoolId): Collection
    {
        return User::where('school_id', $schoolId)
            ->where('role', Role::Nurse->value)
            ->where('is_active', true)
            ->get();
    }

    /** @return Collection<int, User> */
    public static function guardians(Student $student): Collection
    {
        return $student->guardians()->where('is_active', true)->get();
    }

    /** Drivers of the routes the student rides. @return Collection<int, User> */
    public static function drivers(Student $student): Collection
    {
        $ids = $student->busRoutes()->whereNotNull('driver_id')->pluck('driver_id');

        return User::whereIn('id', $ids)->where('is_active', true)->get();
    }
}
