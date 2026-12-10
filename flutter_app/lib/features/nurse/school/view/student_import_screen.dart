import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/repositories/student_repository.dart';
import '../widgets/school_widgets.dart';

/// Columns the server accepts for each imported student.
const List<String> _columns = ['name', 'name_ar', 'grade', 'section', 'national_id', 'date_of_birth', 'gender', 'blood_type'];

/// Splits one CSV line, honouring double quotes.
List<String> _splitCsvLine(String line) {
  final out = <String>[];
  final buf = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (quoted && i + 1 < line.length && line[i + 1] == '"') {
        buf.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if ((ch == ',' || ch == ';' || ch == '\t') && !quoted) {
      out.add(buf.toString().trim());
      buf.clear();
    } else {
      buf.write(ch);
    }
  }
  out.add(buf.toString().trim());
  return out;
}

/// Parses CSV text into rows for `StudentRepository.import`. A header line is
/// used when present; otherwise the columns are taken in the order of [_columns].
List<Map<String, dynamic>> parseStudentCsv(String text) {
  final lines = const LineSplitter().convert(text.replaceAll('﻿', '')).where((l) => l.trim().isNotEmpty).toList();
  if (lines.isEmpty) return const [];
  var header = _columns;
  var start = 0;
  final first = _splitCsvLine(lines.first).map((c) => c.toLowerCase().replaceAll(' ', '_')).toList();
  if (first.contains('name')) {
    header = first;
    start = 1;
  }
  final rows = <Map<String, dynamic>>[];
  for (final line in lines.skip(start)) {
    final cells = _splitCsvLine(line);
    final row = <String, dynamic>{};
    for (var i = 0; i < header.length && i < cells.length; i++) {
      if (_columns.contains(header[i]) && cells[i].isNotEmpty) row[header[i]] = cells[i];
    }
    if (row.isNotEmpty) rows.add(row);
  }
  return rows;
}

/// `/nurse/school/students/import`: bulk import from CSV. Pops `true` when
/// students were created.
class SchoolStudentImportScreen extends StatefulWidget {
  const SchoolStudentImportScreen({super.key});

  @override
  State<SchoolStudentImportScreen> createState() => _SchoolStudentImportScreenState();
}

class _SchoolStudentImportScreenState extends State<SchoolStudentImportScreen> {
  final _text = TextEditingController();
  List<Map<String, dynamic>> _rows = const [];
  bool _busy = false;
  Map<String, dynamic>? _result;
  bool _created = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() => _rows = parseStudentCsv(_text.text)));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['csv', 'txt'], withData: true);
      final f = res?.files.singleOrNull;
      if (f?.bytes == null) return;
      _text.text = utf8.decode(f!.bytes!, allowMalformed: true);
    } catch (e) {
      if (mounted) showSnack(context, context.trRead(en: 'Could not read the file', ar: 'تعذّرت قراءة الملف'), error: true);
    }
  }

  Future<void> _import() async {
    if (_rows.isEmpty) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final result = await sl<StudentRepository>().import(_rows);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = result;
        if (((result['created_count'] as num?) ?? 0) > 0) _created = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, StudentRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = (_result?['created_count'] as num?)?.toInt() ?? 0;
    final failed = (_result?['failed_count'] as num?)?.toInt() ?? 0;
    final errors = (_result?['errors'] as List? ?? const []).cast<Map>();

    return SchoolPage(
      title: context.tr(en: 'Import students', ar: 'استيراد الطلاب'),
      onBack: () => context.pop(_created),
      bottomBar: BottomAction(
        label: _rows.isEmpty
            ? context.tr(en: 'Import', ar: 'استيراد')
            : context.tr(en: 'Import ${_rows.length} students', ar: 'استيراد ${_rows.length} طالب'),
        icon: LucideIcons.upload,
        busy: _busy,
        onPressed: _rows.isEmpty ? null : _import,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SchooKeepCard(
              color: SchooKeepColors.brandGreenLight,
              borderColor: SchooKeepColors.primary.withAlpha(60),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr(en: 'How to import', ar: 'طريقة الاستيراد'),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: SchooKeepColors.primary)),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      en: 'Paste the list from a spreadsheet or choose a CSV file. One student per line. The first line may name the columns:',
                      ar: 'الصق القائمة من جدول بيانات أو اختر ملف CSV. طالب واحد في كل سطر. يمكن أن يحمل السطر الأول أسماء الأعمدة:',
                    ),
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(_columns.join(','),
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: SchooKeepColors.textPrimary)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      en: 'Only the name is required. Grade is a number (for example 4). Gender is male or female. Dates as YYYY-MM-DD. National number: 10 digits.',
                      ar: 'الاسم فقط إلزامي. الصف رقم (مثلاً 4). الجنس male أو female. التاريخ بصيغة YYYY-MM-DD. الرقم الوطني: 10 أرقام.',
                    ),
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickFile,
              icon: const Icon(LucideIcons.fileUp, size: 16),
              label: Text(context.tr(en: 'Choose a CSV file', ar: 'اختر ملف CSV')),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _text,
                maxLines: 10,
                minLines: 6,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: fieldDecoration(context.tr(en: 'Or paste the list here', ar: 'أو الصق القائمة هنا')),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(en: '${_rows.length} rows ready', ar: '${_rows.length} صف جاهز'),
              style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
            ),
            if (_result != null) ...[
              const SizedBox(height: 16),
              SchooKeepCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusPill(
                            label: context.tr(en: 'Created: $created', ar: 'أُنشئ: $created'),
                            color: SchooKeepColors.accent,
                            icon: LucideIcons.checkCircle2),
                        const SizedBox(width: 8),
                        StatusPill(
                            label: context.tr(en: 'Errors: $failed', ar: 'أخطاء: $failed'),
                            color: failed > 0 ? SchooKeepColors.error : SchooKeepColors.textSecondary,
                            icon: LucideIcons.xCircle),
                      ],
                    ),
                    for (final err in errors) ...[
                      const SizedBox(height: 10),
                      Text(context.tr(en: 'Row ${err['row']}', ar: 'الصف ${err['row']}'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: SchooKeepColors.error)),
                      for (final entry in ((err['errors'] as Map?) ?? const {}).entries)
                        Text('${entry.key}: ${entry.value is List ? (entry.value as List).join(' ') : entry.value}',
                            style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
