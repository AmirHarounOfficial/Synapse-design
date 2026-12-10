<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ChatbotConversationResource;
use App\Models\ChatbotConversation;
use App\Models\User;
use App\Services\OpenRouterService;
use App\Support\Access;
use App\Support\Notify;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;

/**
 * Parent questions. The AI assistant answers first (through the server only —
 * the app holds no AI key); when a parent asks for a person, the conversation
 * goes to the school nurses (the secretary's queue in the Saudi version).
 */
class ChatbotController extends Controller
{
    private function visible(User $user): Builder
    {
        $query = ChatbotConversation::query()->where('school_id', $user->school_id);

        return $user->isNurse() ? $query : $query->where('parent_id', $user->id);
    }

    /// GET /api/chatbot-conversations?status= — nurse: the queue; parent: their own conversations.
    public function index(Request $request)
    {
        $query = $this->visible($request->user())->withCount('messages');

        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }
        $query->orderByRaw("CASE WHEN status = 'pending' THEN 0 ELSE 1 END")->orderByDesc('updated_at');

        return ChatbotConversationResource::collection($query->paginate(50));
    }

    public function show(Request $request, ChatbotConversation $chatbotConversation)
    {
        abort_unless($this->visible($request->user())->whereKey($chatbotConversation->id)->exists(), 404);

        return new ChatbotConversationResource($chatbotConversation->load('messages'));
    }

    /// POST /api/chatbot-conversations/{conversation}/messages {body} — nurse answers, or the parent adds to it.
    public function storeMessage(Request $request, ChatbotConversation $chatbotConversation)
    {
        $user = $request->user();
        abort_unless($this->visible($user)->whereKey($chatbotConversation->id)->exists(), 404);
        $data = $request->validate(['body' => ['required', 'string', 'max:5000']]);

        $chatbotConversation->messages()->create([
            'sender' => $user->isNurse() ? 'staff' : 'parent',
            'body' => $data['body'],
        ]);
        if ($user->isNurse()) {
            $chatbotConversation->update(['status' => 'assigned', 'assigned_to' => $user->id]);
            Notify::send(User::find($chatbotConversation->parent_id), 'chat_reply',
                ['The school answered', "{$user->name}: ".str($data['body'])->limit(80)],
                ['ردت المدرسة', "{$user->name}: ".str($data['body'])->limit(80)],
                ['conversation_id' => $chatbotConversation->id]);
        } else {
            $chatbotConversation->update(['status' => $chatbotConversation->assigned_to ? 'assigned' : 'pending']);
            $to = $chatbotConversation->assigned_to
                ? User::whereKey($chatbotConversation->assigned_to)->get()
                : Access::nurses($user->school_id);
            Notify::send($to, 'chat_message',
                ['Parent question', "{$user->name}: {$chatbotConversation->subject}"],
                ['سؤال من ولي أمر', "{$user->name}: {$chatbotConversation->subject}"],
                ['conversation_id' => $chatbotConversation->id]);
        }
        $chatbotConversation->touch();

        return new ChatbotConversationResource($chatbotConversation->load('messages'));
    }

    /// POST /api/chatbot-conversations/{conversation}/resolve — nurse.
    public function resolve(Request $request, ChatbotConversation $chatbotConversation)
    {
        abort_unless($chatbotConversation->school_id === $request->user()->school_id, 404);
        $chatbotConversation->update(['status' => 'resolved']);

        return new ChatbotConversationResource($chatbotConversation->load('messages'));
    }

    /// POST /api/chatbot-conversations {subject, body, priority?} — a parent asks the school nurses.
    public function store(Request $request)
    {
        $data = $request->validate([
            'subject' => ['required', 'string', 'max:255'],
            'body' => ['required', 'string', 'max:5000'],
            'priority' => ['sometimes', 'in:low,normal,high'],
        ]);
        $user = $request->user();
        $conversation = ChatbotConversation::create([
            'school_id' => $user->school_id,
            'parent_id' => $user->id,
            'parent_name' => $user->name,
            'subject' => $data['subject'],
            'status' => 'pending',
            'priority' => $data['priority'] ?? 'normal',
        ]);
        $conversation->messages()->create(['sender' => 'parent', 'body' => $data['body']]);
        Notify::send(Access::nurses($user->school_id), 'chat_message',
            ['Parent question', "{$user->name}: {$conversation->subject}"],
            ['سؤال من ولي أمر', "{$user->name}: {$conversation->subject}"],
            ['conversation_id' => $conversation->id]);

        return (new ChatbotConversationResource($conversation->load('messages')))->response()->setStatusCode(201);
    }

    /// POST /api/chatbot/ask {message, history?, conversation_id?} — the AI assistant.
    public function askAi(Request $request, OpenRouterService $aiService)
    {
        $data = $request->validate([
            'message' => ['required', 'string', 'max:4000'],
            'history' => ['sometimes', 'array', 'max:30'],
            'conversation_id' => ['sometimes', 'nullable', 'integer'],
        ]);
        $user = $request->user();
        // The role comes from the account, never from the request.
        $reply = $aiService->chat($data['message'], $data['history'] ?? [], $user->role->value, $user);

        if (! empty($data['conversation_id'])) {
            $conversation = $this->visible($user)->whereKey($data['conversation_id'])->first();
            if ($conversation) {
                $conversation->messages()->create(['sender' => 'parent', 'body' => $data['message']]);
                $conversation->messages()->create(['sender' => 'bot', 'body' => $reply]);
            }
        }

        return response()->json([
            'success' => true,
            'reply' => $reply,
            'response' => $reply,
            'timestamp' => now()->toIso8601String(),
        ]);
    }
}
