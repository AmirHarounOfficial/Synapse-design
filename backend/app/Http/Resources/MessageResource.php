<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MessageResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        // For a group message the reader sees their own read state.
        $status = $this->status;
        $readAt = $this->read_at;
        if ($this->resource->isShared() && $request->user()?->id !== $this->sender_id) {
            $mine = $this->relationLoaded('reads')
                ? $this->reads->firstWhere('user_id', $request->user()?->id)
                : $this->reads()->where('user_id', $request->user()?->id)->first();
            $status = $mine ? 'read' : 'unread';
            $readAt = $mine?->read_at;
        }

        return [
            'id' => $this->id,
            'school_id' => $this->school_id,
            'sender_id' => $this->sender_id,
            'sender_name' => $this->sender_name,
            'recipient_id' => $this->recipient_id,
            'recipient_type' => $this->recipient_type,
            'target_sector' => $this->target_sector,
            'recipient_ids' => $this->recipient_ids,
            'category' => $this->category,
            'subject' => $this->subject,
            'body' => $this->body,
            'status' => $status,
            'parent_message_id' => $this->parent_message_id,
            'replies_count' => $this->whenCounted('replies'),
            'read_at' => $readAt?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'recipient' => $this->whenLoaded('recipient', fn () => $this->recipient ? [
                'id' => $this->recipient->id,
                'name' => $this->recipient->name,
                'role' => $this->recipient->role,
            ] : null),
            'replies' => MessageResource::collection($this->whenLoaded('replies')),
        ];
    }
}
