import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';

/// A file chosen by the parent, ready for `DocumentRepository.uploadBytes`.
class PickedFile {
  const PickedFile(this.bytes, this.name);

  final Uint8List bytes;
  final String name;

  String get sizeLabel {
    final kb = bytes.length / 1024;
    return kb < 1024 ? '${kb.toStringAsFixed(0)} KB' : '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

/// Largest file the server accepts for a document (10 MB).
const int maxUploadBytes = 10 * 1024 * 1024;

/// Lets the parent take a photo, pick one from the gallery or choose a PDF.
Future<PickedFile?> pickDocumentFile(BuildContext context) async {
  final source = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!kIsWeb)
            ListTile(
              leading: const Icon(LucideIcons.camera, color: SchooKeepColors.primary),
              title: Text(ctx.tr(en: 'Take a photo', ar: 'التقاط صورة')),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
          ListTile(
            leading: const Icon(LucideIcons.image, color: SchooKeepColors.primary),
            title: Text(ctx.tr(en: 'Choose a photo', ar: 'اختيار صورة')),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          ListTile(
            leading: const Icon(LucideIcons.fileText, color: SchooKeepColors.primary),
            title: Text(ctx.tr(en: 'Choose a PDF or file', ar: 'اختيار ملف PDF أو ملف آخر')),
            onTap: () => Navigator.pop(ctx, 'file'),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;

  if (source == 'file') {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'heic'],
      withData: true,
    );
    final f = result?.files.singleOrNull;
    if (f == null || f.bytes == null) return null;
    return PickedFile(f.bytes!, f.name);
  }

  final image = await ImagePicker().pickImage(
    source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
    imageQuality: 80,
    maxWidth: 2000,
  );
  if (image == null) return null;
  return PickedFile(await image.readAsBytes(), image.name);
}

/// Card that shows the chosen file or a button to choose one.
class FilePickField extends StatelessWidget {
  const FilePickField({super.key, required this.file, required this.onPick, required this.label, this.onClear});

  final PickedFile? file;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final String label;

  @override
  Widget build(BuildContext context) {
    final f = file;
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SchooKeepColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: f == null ? SchooKeepColors.border : SchooKeepColors.primary),
        ),
        child: Row(
          children: [
            Icon(f == null ? LucideIcons.upload : LucideIcons.fileCheck, color: SchooKeepColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f?.name ?? label, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    f == null
                        ? context.tr(en: 'Photo or PDF, up to 10 MB', ar: 'صورة أو ملف PDF حتى 10 ميغابايت')
                        : f.sizeLabel,
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (f != null && onClear != null)
              IconButton(onPressed: onClear, icon: const Icon(LucideIcons.x, size: 18)),
          ],
        ),
      ),
    );
  }
}
