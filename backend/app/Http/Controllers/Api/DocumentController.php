<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\DocumentResource;
use App\Models\Document;
use App\Models\User;
use App\Support\Access;
use App\Support\Audit;
use App\Support\Notify;
use Illuminate\Http\Request;

/**
 * Health documents (vaccination card, medical report, prescription, insurance…).
 * Parents upload for their own children; the nurse reviews. The nurse may also
 * upload, for example a photo of a paper prescription.
 */
class DocumentController extends Controller
{
    /// GET /api/documents?status=&student_id=&type=
    public function index(Request $request)
    {
        $query = Access::scope(Document::query(), $request->user())->with('student');

        foreach (['status', 'type'] as $field) {
            if ($request->filled($field)) {
                $query->where($field, $request->string($field));
            }
        }
        if ($request->filled('student_id')) {
            $query->where('student_id', $request->integer('student_id'));
        }

        return DocumentResource::collection($query->latest()->paginate(50));
    }

    public function show(Request $request, Document $document)
    {
        Access::student($request->user(), $document->student_id);

        return new DocumentResource($document->load('student'));
    }

    /// POST /api/documents (multipart)
    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'file' => ['required', 'file', 'mimes:pdf,jpg,jpeg,png,heic,webp', 'max:10240'],
            'student_id' => ['required', 'integer'],
            'type' => ['nullable', 'in:vaccination,medical_report,prescription,insurance_card,consent,emergency_photo,other'],
            'title' => ['nullable', 'string', 'max:255'],
            'expiry_date' => ['nullable', 'date'],
        ]);
        $student = Access::student($user, $data['student_id']);
        abort_if($user->isParent() && ! Access::isGuardian($user, $student), 404);

        $path = $request->file('file')->store('documents', 'public');
        $document = Document::create([
            'student_id' => $student->id,
            'type' => $data['type'] ?? 'other',
            'title' => $data['title'] ?? $request->file('file')->getClientOriginalName(),
            'file_path' => $path,
            // A document the nurse adds herself needs no review.
            'status' => $user->isNurse() ? 'approved' : 'pending',
            'reviewed_by' => $user->isNurse() ? $user->id : null,
            'reviewed_at' => $user->isNurse() ? now() : null,
            'expiry_date' => $data['expiry_date'] ?? null,
            'uploaded_by' => $user->id,
        ]);
        Audit::record($user, 'document.uploaded', $document, ['type' => $document->type]);

        if ($user->isParent()) {
            Notify::send(Access::nurses($student->school_id), 'document_review',
                ['Document to review', "{$user->name} uploaded \"{$document->title}\" for {$student->name}."],
                ['مستند بانتظار المراجعة', "رفع {$user->name} المستند \"{$document->title}\" للطالب {$student->name}."],
                ['document_id' => $document->id, 'student_id' => $student->id]);
        }

        return (new DocumentResource($document->load('student')))->response()->setStatusCode(201);
    }

    /// POST /api/documents/{document}/review {status: approved|rejected, notes?} — nurse.
    public function review(Request $request, Document $document)
    {
        $user = $request->user();
        $student = Access::student($user, $document->student_id);
        $data = $request->validate([
            'status' => ['required', 'in:approved,rejected'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        $document->update([
            'status' => $data['status'],
            'notes' => $data['notes'] ?? $document->notes,
            'reviewed_by' => $user->id,
            'reviewed_at' => now(),
        ]);
        Audit::record($user, 'document.'.$data['status'], $document);

        $uploader = $document->uploaded_by ? User::find($document->uploaded_by) : null;
        if ($uploader?->isParent()) {
            $ok = $data['status'] === 'approved';
            $why = $data['notes'] ? " {$data['notes']}" : '';
            Notify::send($uploader, 'document_reviewed',
                [$ok ? 'Document accepted' : 'Please upload again', "\"{$document->title}\" for {$student->name} was ".($ok ? 'accepted.' : 'not accepted.').$why],
                [$ok ? 'تم قبول المستند' : 'يرجى إعادة الرفع', "المستند \"{$document->title}\" للطالب {$student->name} ".($ok ? 'تم قبوله.' : 'لم يُقبل.').$why],
                ['document_id' => $document->id, 'student_id' => $student->id]);
        }

        return new DocumentResource($document->load('student'));
    }
}
