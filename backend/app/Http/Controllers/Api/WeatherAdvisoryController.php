<?php

namespace App\Http\Controllers\Api;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Resources\WeatherAdvisoryResource;
use App\Models\User;
use App\Models\WeatherAdvisory;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * School advisories — weather (heat, dust, snow, storm, rain, fog) and health
 * (outbreak). The nurse issues them (the principal did in the Saudi version);
 * every parent and bus driver of the school is notified.
 */
class WeatherAdvisoryController extends Controller
{
    private const KINDS = 'heat,dust,snow,storm,rain,fog,outbreak,other';

    /// GET /api/weather-advisories?active=
    public function index(Request $request)
    {
        $query = WeatherAdvisory::query()->where('school_id', $request->user()->school_id);

        if ($request->filled('active')) {
            $query->where('active', $request->boolean('active'));
        }

        return WeatherAdvisoryResource::collection($query->latest()->paginate(50));
    }

    public function show(Request $request, WeatherAdvisory $weatherAdvisory)
    {
        abort_unless($weatherAdvisory->school_id === $request->user()->school_id, 404);

        return new WeatherAdvisoryResource($weatherAdvisory);
    }

    private function rules(bool $creating): array
    {
        return [
            'kind' => [$creating ? 'required' : 'sometimes', 'in:'.self::KINDS],
            'severity' => ['nullable', 'in:advisory,warning,severe'],
            'message' => [$creating ? 'required' : 'sometimes', 'string', 'max:2000'],
            'message_ar' => ['nullable', 'string', 'max:2000'],
            'active' => ['boolean'],
            'starts_at' => ['nullable', 'date'],
            'ends_at' => ['nullable', 'date'],
        ];
    }

    public function store(Request $request)
    {
        $user = $request->user();
        $advisory = WeatherAdvisory::create($request->validate($this->rules(true)) + ['school_id' => $user->school_id]);
        Audit::record($user, 'advisory.issued', $advisory);
        if ($advisory->active ?? true) {
            $this->announce($advisory, $user);
        }

        return (new WeatherAdvisoryResource($advisory))->response()->setStatusCode(201);
    }

    public function update(Request $request, WeatherAdvisory $weatherAdvisory)
    {
        $user = $request->user();
        abort_unless($weatherAdvisory->school_id === $user->school_id, 404);
        $weatherAdvisory->update($request->validate($this->rules(false)));
        Audit::record($user, 'advisory.updated', $weatherAdvisory);
        if ($request->has('active') && ! $weatherAdvisory->active) {
            $this->announce($weatherAdvisory, $user, lifted: true);
        }

        return new WeatherAdvisoryResource($weatherAdvisory);
    }

    public function destroy(Request $request, WeatherAdvisory $weatherAdvisory)
    {
        abort_unless($weatherAdvisory->school_id === $request->user()->school_id, 404);
        Audit::record($request->user(), 'advisory.deleted', $weatherAdvisory);
        $weatherAdvisory->delete();

        return response()->noContent();
    }

    private function announce(WeatherAdvisory $a, User $by, bool $lifted = false): void
    {
        $users = User::where('school_id', $a->school_id)->where('is_active', true)
            ->whereIn('role', [Role::Parent->value, Role::BusDriver->value, Role::Nurse->value])->get();
        Notify::send($users, $lifted ? 'advisory_lifted' : 'advisory',
            [$lifted ? 'Advisory lifted' : 'School advisory', $lifted ? 'The school advisory has ended: '.$a->message : $a->message],
            [$lifted ? 'انتهاء التنبيه' : 'تنبيه من المدرسة', $lifted ? 'انتهى تنبيه المدرسة: '.($a->message_ar ?: $a->message) : ($a->message_ar ?: $a->message)],
            ['advisory_id' => $a->id], $by);
    }
}
