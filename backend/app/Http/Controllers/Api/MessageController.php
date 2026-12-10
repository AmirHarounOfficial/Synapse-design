<?php

namespace App\Http\Controllers\Api;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Resources\MessageResource;
use App\Models\Message;
use App\Models\Student;
use App\Models\User;
use App\Support\Access;
use App\Support\Notify;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Validation\ValidationException;

/**
 * School messages.
 *  - The nurse writes to one person or to a group: all_parents, all_drivers,
 *    all_school, or grade_<n> (the parents of one grade).
 *  - Parents and drivers write to the school nurses (recipient_type "nurses")
 *    or to one nurse, and reply to messages they received.
 * Everyone sees only the messages they sent or that were addressed to them.
 */
class MessageController extends Controller
{
    /** Group codes that include this user. */
    private function sectorsFor(User $user): array
    {
        return match ($user->role) {
            Role::Parent => array_merge(['all_parents', 'all_school'], $user->children()->pluck('grade')
                ->filter()->unique()->map(fn ($g) => 'grade_'.$g)->all()),
            Role::BusDriver => ['all_drivers', 'all_school'],
            default => ['all_school'],
        };
    }

    private function visible(User $user): Builder
    {
        return Message::query()
            ->where('school_id', $user->school_id)
            ->where(function ($q) use ($user) {
                $q->where('sender_id', $user->id)
                    ->orWhere('recipient_id', $user->id)
                    ->orWhere(fn ($s) => $s->where('recipient_type', 'sector')->whereIn('target_sector', $this->sectorsFor($user)))
                    ->orWhere(fn ($m) => $m->where('recipient_type', 'multi')->whereJsonContains('recipient_ids', $user->id));
                if ($user->isNurse()) {
                    // Nurses share the school inbox: messages to "the nurses" and all group messages.
                    $q->orWhereIn('recipient_type', ['nurses', 'sector']);
                }
            });
    }

    /// GET /api/messages?status=&category=&box=inbox|sent
    public function index(Request $request)
    {
        $user = $request->user();
        $query = $this->visible($user)->whereNull('parent_message_id')->withCount('replies');

        $query->with(['reads' => fn ($r) => $r->where('user_id', $user->id)]);
        if ($request->filled('status')) {
            $status = $request->string('status')->toString();
            if (in_array($status, ['read', 'unread'], true)) {
                // Group messages use the person's own read state.
                $query->where(fn ($q) => $q
                    ->where(fn ($own) => $own->whereNotIn('recipient_type', ['sector', 'multi'])->where('status', $status))
                    ->orWhere(fn ($group) => $group->whereIn('recipient_type', ['sector', 'multi'])
                        ->{$status === 'read' ? 'whereHas' : 'whereDoesntHave'}('reads', fn ($r) => $r->where('user_id', $user->id))));
            } else {
                $query->where('status', $status);
            }
        }
        if ($request->filled('category')) {
            $query->where('category', $request->string('category'));
        }
        if ($request->string('box')->toString() === 'sent') {
            $query->where('sender_id', $user->id);
        } elseif ($request->string('box')->toString() === 'inbox') {
            $query->where('sender_id', '!=', $user->id);
        }

        return MessageResource::collection($query->latest()->paginate(50));
    }

    public function show(Request $request, Message $message)
    {
        abort_unless($this->visible($request->user())->whereKey($message->id)->exists(), 404);

        return new MessageResource($message->load(['recipient', 'replies']));
    }

    /// POST /api/messages
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'subject' => ['required', 'string', 'max:255'],
            'body' => ['required', 'string', 'max:5000'],
            'category' => ['sometimes', 'in:general,health,attendance,transport,urgent'],
            'recipient_type' => ['sometimes', 'in:individual,sector,multi,nurses'],
            'recipient_id' => ['nullable', 'integer'],
            'target_sector' => ['nullable', 'string', 'max:32'],
            'recipient_ids' => ['nullable', 'array', 'max:500'],
            'recipient_ids.*' => ['integer'],
        ]);
        $type = $data['recipient_type'] ?? ($data['recipient_id'] ?? null ? 'individual' : ($user->isNurse() ? 'sector' : 'nurses'));
        $recipients = $this->recipients($user, $type, $data);

        $message = Message::create([
            'school_id' => $user->school_id,
            'sender_id' => $user->id,
            'sender_name' => $user->name,
            'recipient_id' => $type === 'individual' ? $data['recipient_id'] : null,
            'recipient_type' => $type,
            'target_sector' => $type === 'sector' ? $data['target_sector'] : null,
            'recipient_ids' => $type === 'multi' ? array_values(array_unique($data['recipient_ids'])) : null,
            'category' => $data['category'] ?? 'general',
            'subject' => $data['subject'],
            'body' => $data['body'],
            'status' => 'unread',
        ]);
        Notify::send($recipients, 'message',
            [$message->category === 'urgent' ? 'Urgent message' : 'New message', "{$user->name}: {$message->subject}"],
            [$message->category === 'urgent' ? 'رسالة عاجلة' : 'رسالة جديدة', "{$user->name}: {$message->subject}"],
            ['message_id' => $message->id], $user);

        return (new MessageResource($message))->response()->setStatusCode(201);
    }

    /** Who receives a new message; also checks the sender may write to them. */
    private function recipients(User $user, string $type, array $data): Collection
    {
        $school = User::where('school_id', $user->school_id)->where('is_active', true);

        if ($type === 'nurses') {
            return Access::nurses($user->school_id);
        }
        if ($type === 'individual') {
            $to = (clone $school)->whereKey($data['recipient_id'] ?? 0)->first();
            // Parents and drivers write only to nurses; nurses write to anyone in the school.
            if ($to === null || (! $user->isNurse() && ! $to->isNurse())) {
                throw ValidationException::withMessages(['recipient_id' => 'You cannot send a message to this person.']);
            }

            return collect([$to]);
        }
        if (! $user->isNurse()) {
            throw ValidationException::withMessages(['recipient_type' => 'Only the school nurse can send group messages.']);
        }
        if ($type === 'multi') {
            return (clone $school)->whereIn('id', $data['recipient_ids'] ?? [])->get();
        }

        $sector = $data['target_sector'] ?? '';
        if (str_starts_with($sector, 'grade_')) {
            $grade = substr($sector, 6);

            return (clone $school)->where('role', Role::Parent->value)
                ->whereHas('children', fn ($q) => $q->where('grade', $grade))->get();
        }

        return match ($sector) {
            'all_parents' => (clone $school)->where('role', Role::Parent->value)->get(),
            'all_drivers' => (clone $school)->where('role', Role::BusDriver->value)->get(),
            'all_school' => (clone $school)->get(),
            default => throw ValidationException::withMessages(['target_sector' => 'Choose all_parents, all_drivers, all_school or grade_<n>.']),
        };
    }

    public function markRead(Request $request, Message $message)
    {
        $user = $request->user();
        abort_unless($this->visible($user)->whereKey($message->id)->exists(), 404);
        if ($message->sender_id !== $user->id) {
            if ($message->isShared()) {
                $message->reads()->firstOrCreate(['user_id' => $user->id], ['read_at' => now()]);
            } else {
                $message->update(['status' => $message->status === 'replied' ? 'replied' : 'read', 'read_at' => now()]);
            }
        }
        $message->load(['reads' => fn ($r) => $r->where('user_id', $user->id)]);

        return new MessageResource($message);
    }

    /// POST /api/messages/{message}/reply {body} — goes back to the other side of the conversation.
    public function reply(Request $request, Message $message)
    {
        $user = $request->user();
        abort_unless($this->visible($user)->whereKey($message->id)->exists(), 404);
        $data = $request->validate(['body' => ['required', 'string', 'max:5000']]);
        $root = $message->parent_message_id ? Message::find($message->parent_message_id) : $message;

        // Replying to your own message continues the thread with its recipient
        // (all nurses for a message to "the nurses"); otherwise the reply goes to the sender.
        $to = $root->sender_id === $user->id
            ? ($root->recipient_type === 'nurses' ? Access::nurses($user->school_id) : collect([$root->recipient])->filter())
            : collect([User::find($root->sender_id)])->filter();

        $reply = Message::create([
            'school_id' => $user->school_id,
            'sender_id' => $user->id,
            'sender_name' => $user->name,
            'recipient_id' => $to->count() === 1 ? $to->first()->id : null,
            'recipient_type' => $to->count() === 1 ? 'individual' : 'nurses',
            'category' => $root->category,
            'subject' => 'Re: '.$root->subject,
            'body' => $data['body'],
            'status' => 'unread',
            'parent_message_id' => $root->id,
        ]);
        $root->update(['status' => 'replied']);
        Notify::send($to, 'message',
            ['New reply', "{$user->name}: {$root->subject}"],
            ['رد جديد', "{$user->name}: {$root->subject}"],
            ['message_id' => $root->id], $user);

        return (new MessageResource($reply))->response()->setStatusCode(201);
    }

    /// GET /api/messages/recipients — the people this user may write to.
    public function recipientsList(Request $request)
    {
        $user = $request->user();
        $query = User::where('school_id', $user->school_id)->where('is_active', true)->where('id', '!=', $user->id);
        if (! $user->isNurse()) {
            $query->where('role', Role::Nurse->value);
        }

        return response()->json(['data' => $query->orderBy('role')->orderBy('name')->get()->map(fn ($u) => [
            'id' => $u->id,
            'name' => $u->name,
            'role' => $u->role->value,
            'children' => $u->isParent() ? $u->children->map(fn (Student $s) => ['id' => $s->id, 'name' => $s->name, 'grade' => $s->grade]) : [],
        ])]);
    }
}
