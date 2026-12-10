import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/network/api_error.dart';
import '../../../core/router/safe_back.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../../data/models/authorized_person.dart';
import '../../../data/repositories/pickup_repository.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';
import '../widgets/qr_code.dart';

const _relationships = [
  (value: 'Father', en: 'Father', ar: 'الأب'),
  (value: 'Mother', en: 'Mother', ar: 'الأم'),
  (value: 'Grandfather', en: 'Grandfather', ar: 'الجد'),
  (value: 'Grandmother', en: 'Grandmother', ar: 'الجدة'),
  (value: 'Brother', en: 'Brother', ar: 'الأخ'),
  (value: 'Sister', en: 'Sister', ar: 'الأخت'),
  (value: 'Uncle', en: 'Uncle', ar: 'العم / الخال'),
  (value: 'Aunt', en: 'Aunt', ar: 'العمة / الخالة'),
  (value: 'Family driver', en: 'Family driver', ar: 'سائق العائلة'),
  (value: 'Other', en: 'Other', ar: 'أخرى'),
];

String relationshipLabel(BuildContext c, String? value) {
  for (final r in _relationships) {
    if (r.value.toLowerCase() == value?.toLowerCase()) return c.tr(en: r.en, ar: r.ar);
  }
  return value ?? '';
}

/// Finds an authorised person among all the parent's children (for deep links
/// where the person was not passed along).
Future<AuthorizedPerson> _findPerson(int id) async {
  for (final c in ParentChildren.all) {
    final people = await sl<PickupRepository>().authorizedPersonsForStudent(c.id);
    for (final p in people) {
      if (p.id == id) return p;
    }
  }
  throw StateError('not found');
}

/// `/parent/app/pickups`: people allowed to collect the child, with their QR
/// codes for the nurse at the school gate or the driver at the bus stop.
class ParentPickupsScreen extends StatelessWidget {
  const ParentPickupsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ParentPage(
      title: context.tr(en: 'Authorised pickups', ar: 'الأشخاص المخوّلون بالاستلام'),
      inShell: true,
      showAiButton: true,
      body: ChildScope(builder: (context, child) => AuthorizedPersonsList(child: child)),
    );
  }
}

class AuthorizedPersonsList extends StatelessWidget {
  const AuthorizedPersonsList({super.key, required this.child, this.compact = false});

  final ChildSummary child;

  /// In onboarding: no explanation header and no bottom padding for the tab bar.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LoadView<List<AuthorizedPerson>>(
      load: () async {
        final people = await sl<PickupRepository>().authorizedPersonsForStudent(child.id);
        return people..sort((a, b) => (a.isActive == b.isActive) ? 0 : (a.isActive ? -1 : 1));
      },
      builder: (context, people, reload) {
        Future<void> add() async {
          await context.push('/parent/app/pickups/new');
          await reload();
        }

        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, compact ? 16 : 120),
            children: [
              if (!compact)
                NoticeBox(
                  icon: LucideIcons.qrCode,
                  text: context.tr(
                    en: 'Each person has their own QR code. They show it to the nurse at the school gate or to the bus driver at the stop. Without a valid code the child is not handed over.',
                    ar: 'لكل شخص رمز QR خاص به. يعرضه على ممرضة المدرسة عند البوابة أو على سائق الحافلة عند الموقف. لا يُسلَّم الطفل دون رمز صالح.',
                  ),
                ),
              SchooKeepButton(
                label: context.tr(en: 'Add a person', ar: 'إضافة شخص'),
                icon: LucideIcons.userPlus,
                onPressed: add,
              ),
              const SizedBox(height: 12),
              if (people.isEmpty)
                EmptyState(
                  icon: LucideIcons.users,
                  title: context.tr(en: 'Nobody added yet', ar: 'لم تتم إضافة أحد بعد'),
                  message: context.tr(
                    en: 'Add the people who may collect ${firstName(context, child)}, including yourself.',
                    ar: 'أضف الأشخاص الذين يمكنهم استلام ${firstName(context, child)}، ومنهم أنت.',
                  ),
                )
              else
                for (final p in people) _PersonCard(person: p, reload: reload),
            ],
          ),
        );
      },
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.person, required this.reload});

  final AuthorizedPerson person;
  final Future<void> Function() reload;

  Future<void> _newCode(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: context.tr(en: 'Make a new QR code?', ar: 'إنشاء رمز QR جديد؟'),
      message: context.tr(
        en: 'The old code of ${person.name} stops working at once (for example if a phone was lost).',
        ar: 'يتوقف الرمز القديم لـ ${person.name} عن العمل فوراً (مثلاً إذا فُقد الهاتف).',
      ),
      confirmLabel: context.tr(en: 'New code', ar: 'رمز جديد'),
    );
    if (!ok || !context.mounted) return;
    await runAction(context, () => sl<PickupRepository>().newCode(person.id),
        success: context.tr(en: 'New code ready.', ar: 'الرمز الجديد جاهز.'));
    await reload();
  }

  Future<void> _deactivate(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: context.tr(en: 'Remove ${person.name}?', ar: 'إزالة ${person.name}؟'),
      message: context.tr(
        en: 'Their QR code stops working and they can no longer collect the child.',
        ar: 'يتوقف رمز QR الخاص به ولن يتمكن من استلام الطفل بعد الآن.',
      ),
      confirmLabel: context.tr(en: 'Remove', ar: 'إزالة'),
      danger: true,
    );
    if (!ok || !context.mounted) return;
    await runAction(context, () => sl<PickupRepository>().deactivateAuthorizedPerson(person.id),
        success: context.tr(en: 'Removed.', ar: 'تمت الإزالة.'));
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = person;
    return Opacity(
      opacity: p.isActive ? 1 : 0.55,
      child: SchooKeepCard(
        margin: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: SchooKeepColors.brandGreenLight,
                  child: Text(p.initials, style: const TextStyle(color: SchooKeepColors.primary, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        [relationshipLabel(context, p.relationship), ?p.phone].where((s) => s.isNotEmpty).join(' · '),
                        style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (!p.isActive) StatusChip(context.tr(en: 'Removed', ar: 'أُزيل'), SchooKeepColors.textSecondary),
              ],
            ),
            if (p.isActive) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: SchooKeepColors.primary, visualDensity: VisualDensity.compact),
                    onPressed: p.qrToken == null
                        ? null
                        : () async {
                            await context.push('/parent/app/pickups/${p.id}/qr', extra: p);
                            await reload();
                          },
                    icon: const Icon(LucideIcons.qrCode, size: 16),
                    label: Text(context.tr(en: 'Show QR', ar: 'عرض الرمز')),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await context.push('/parent/app/pickups/${p.id}/edit', extra: p);
                      await reload();
                    },
                    icon: const Icon(LucideIcons.pencil, size: 16),
                    label: Text(context.tr(en: 'Edit', ar: 'تعديل')),
                  ),
                  TextButton.icon(
                    onPressed: () => _newCode(context),
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                    label: Text(context.tr(en: 'New code', ar: 'رمز جديد')),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: SchooKeepColors.error),
                    onPressed: () => _deactivate(context),
                    icon: const Icon(LucideIcons.userX, size: 16),
                    label: Text(context.tr(en: 'Remove', ar: 'إزالة')),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---- Add / edit ----

/// `/parent/app/pickups/new` and `/parent/app/pickups/:id/edit`.
class ParentPickupFormScreen extends StatelessWidget {
  const ParentPickupFormScreen({super.key, this.personId, this.person});

  final int? personId;
  final AuthorizedPerson? person;

  @override
  Widget build(BuildContext context) {
    final editing = personId != null;
    return ParentPage(
      title: editing
          ? context.tr(en: 'Edit person', ar: 'تعديل بيانات الشخص')
          : context.tr(en: 'Add a person', ar: 'إضافة شخص'),
      onBack: () => context.safeBack('/parent/app/pickups'),
      body: !editing
          ? ChildScope(
              builder: (context, child) => PickupPersonForm(
                child: child,
                onSaved: (_) => context.safeBack('/parent/app/pickups'),
              ),
            )
          : person != null
              ? PickupPersonForm(person: person, onSaved: (_) => context.safeBack('/parent/app/pickups'))
              : LoadView<AuthorizedPerson>(
                  load: () => _findPerson(personId!),
                  builder: (context, p, _) =>
                      PickupPersonForm(person: p, onSaved: (_) => context.safeBack('/parent/app/pickups')),
                ),
    );
  }
}

/// Form for an authorised person: adds one for [child] or edits [person].
class PickupPersonForm extends StatefulWidget {
  const PickupPersonForm({super.key, this.child, this.person, required this.onSaved, this.submitLabel});

  final ChildSummary? child;
  final AuthorizedPerson? person;
  final void Function(AuthorizedPerson saved) onSaved;
  final String? submitLabel;

  @override
  State<PickupPersonForm> createState() => _PickupPersonFormState();
}

class _PickupPersonFormState extends State<PickupPersonForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.person?.name);
  late final _phone = TextEditingController(text: widget.person?.phone);
  late final _nationalId = TextEditingController(text: widget.person?.nationalId);
  late final _otherRelation = TextEditingController();
  late String _relationship;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final current = widget.person?.relationship;
    final known = _relationships.where((r) => r.value.toLowerCase() == current?.toLowerCase());
    if (current == null || current.isEmpty) {
      _relationship = 'Father';
    } else if (known.isNotEmpty) {
      _relationship = known.first.value;
    } else {
      _relationship = 'Other';
      _otherRelation.text = current;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _nationalId, _otherRelation]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final relationship = _relationship == 'Other' ? _otherRelation.text.trim() : _relationship;
    final phone = _phone.text.trim().isEmpty ? null : Validators.normalizeJordanMobile(_phone.text);
    final nationalId = _nationalId.text.trim().isEmpty ? null : Validators.formatNationalId(_nationalId.text);
    setState(() => _busy = true);
    try {
      final repo = sl<PickupRepository>();
      final saved = widget.person == null
          ? await repo.addAuthorizedPerson(
              studentId: widget.child!.id,
              name: _name.text.trim(),
              relationship: relationship,
              phone: phone,
              nationalId: nationalId,
            )
          : await repo.updateAuthorizedPerson(widget.person!.id, {
              'name': _name.text.trim(),
              'relationship': relationship,
              'phone': phone,
              'national_id': nationalId,
            });
      if (!mounted) return;
      showSnack(context, context.trRead(en: 'Saved.', ar: 'تم الحفظ.'));
      widget.onSaved(saved);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          if (widget.child != null)
            NoticeBox(
              icon: LucideIcons.user,
              text: context.tr(
                en: 'May collect ${childName(context, widget.child!)}.',
                ar: 'يمكنه استلام ${childName(context, widget.child!)}.',
              ),
            ),
          TextFormField(
            controller: _name,
            textInputAction: TextInputAction.next,
            validator: (v) => (v == null || v.trim().length < 3)
                ? context.trRead(en: 'Enter the full name', ar: 'أدخل الاسم الكامل')
                : null,
            decoration: fieldDecoration(context.tr(en: 'Full name', ar: 'الاسم الكامل')),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _relationship,
            isExpanded: true,
            decoration: fieldDecoration(context.tr(en: 'Relationship to the child', ar: 'صلة القرابة بالطفل')),
            items: [
              for (final r in _relationships) DropdownMenuItem(value: r.value, child: Text(context.tr(en: r.en, ar: r.ar))),
            ],
            onChanged: (v) => setState(() => _relationship = v ?? 'Other'),
          ),
          if (_relationship == 'Other') ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _otherRelation,
              validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Required', ar: 'مطلوب') : null,
              decoration: fieldDecoration(context.tr(en: 'Relationship', ar: 'صلة القرابة')),
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return context.trRead(en: 'Required', ar: 'مطلوب');
              return Validators.isValidJordanMobile(v)
                  ? null
                  : context.trRead(
                      en: 'Enter a Jordanian mobile (07X XXX XXXX)', ar: 'أدخل رقم هاتف أردني (07X XXX XXXX)');
            },
            decoration: fieldDecoration(
              context.tr(en: 'Mobile number', ar: 'رقم الهاتف المحمول'),
              hint: JoTokens.phoneHint,
              prefix: const Icon(LucideIcons.phone, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nationalId,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            validator: (v) => (v == null || v.trim().isEmpty || Validators.isValidNationalId(v))
                ? null
                : context.trRead(en: 'The national number has 10 digits', ar: 'الرقم الوطني مكوّن من 10 أرقام'),
            decoration: fieldDecoration(
              context.tr(en: 'National number (optional)', ar: 'الرقم الوطني (اختياري)'),
              helper: context.tr(
                en: 'Helps the nurse check the ID at the gate.',
                ar: 'يساعد الممرضة على التحقق من الهوية عند البوابة.',
              ),
            ),
          ),
          const SizedBox(height: 20),
          SchooKeepButton(
            label: _busy
                ? context.tr(en: 'Saving…', ar: 'جارٍ الحفظ…')
                : widget.submitLabel ?? context.tr(en: 'Save', ar: 'حفظ'),
            icon: LucideIcons.check,
            enabled: !_busy,
            onPressed: _busy ? null : _save,
          ),
        ],
      ),
    );
  }
}

// ---- Full-screen QR ----

/// `/parent/app/pickups/:id/qr`: the person's QR code, full screen.
class ParentPickupQrScreen extends StatelessWidget {
  const ParentPickupQrScreen({super.key, required this.personId, this.person});

  final int personId;
  final AuthorizedPerson? person;

  @override
  Widget build(BuildContext context) {
    return ParentPage(
      title: context.tr(en: 'Pickup QR code', ar: 'رمز الاستلام'),
      onBack: () => context.safeBack('/parent/app/pickups'),
      body: LoadView<AuthorizedPerson>(
        load: () async => person ?? await _findPerson(personId),
        builder: (context, p, _) => _QrView(initial: p),
      ),
    );
  }
}

class _QrView extends StatefulWidget {
  const _QrView({required this.initial});

  final AuthorizedPerson initial;

  @override
  State<_QrView> createState() => _QrViewState();
}

class _QrViewState extends State<_QrView> {
  late AuthorizedPerson _p = widget.initial;

  Future<void> _newCode() async {
    final ok = await confirmDialog(
      context,
      title: context.tr(en: 'Make a new QR code?', ar: 'إنشاء رمز QR جديد؟'),
      message: context.tr(en: 'The old code stops working at once.', ar: 'يتوقف الرمز القديم عن العمل فوراً.'),
      confirmLabel: context.tr(en: 'New code', ar: 'رمز جديد'),
    );
    if (!ok || !mounted) return;
    try {
      final updated = await sl<PickupRepository>().newCode(_p.id);
      if (mounted) setState(() => _p = updated);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = _p.studentId == null ? null : ParentChildren.byId(_p.studentId!);
    final token = _p.qrToken;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Text(_p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
        Center(
          child: Text(
            [relationshipLabel(context, _p.relationship), if (child != null) childName(context, child)].join(' · '),
            style: const TextStyle(color: SchooKeepColors.textSecondary),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SchooKeepColors.border),
            ),
            child: token == null || !_p.isActive
                ? SizedBox(
                    width: 260,
                    height: 260,
                    child: Center(
                      child: Text(context.tr(en: 'No valid code', ar: 'لا يوجد رمز صالح'), textAlign: TextAlign.center),
                    ),
                  )
                : QrCodeView(data: token, size: 260),
          ),
        ),
        const SizedBox(height: 20),
        NoticeBox(
          icon: LucideIcons.scanLine,
          text: context.tr(
            en: 'Show this code to the school nurse at the gate or to the bus driver at the stop. Turn the screen brightness up if it does not scan.',
            ar: 'اعرض هذا الرمز على ممرضة المدرسة عند البوابة أو على سائق الحافلة عند الموقف. ارفع سطوع الشاشة إذا لم تتم قراءته.',
          ),
        ),
        NoticeBox(
          icon: LucideIcons.lock,
          color: SchooKeepColors.warning,
          text: context.tr(
            en: 'Share this code only with ${_p.name}. Anyone holding it can collect the child.',
            ar: 'شارك هذا الرمز مع ${_p.name} فقط. أي شخص يحمله يمكنه استلام الطفل.',
          ),
        ),
        if (_p.isActive)
          SchooKeepButton(
            label: context.tr(en: 'Make a new code', ar: 'إنشاء رمز جديد'),
            icon: LucideIcons.refreshCw,
            variant: SchooKeepButtonVariant.outline,
            onPressed: _newCode,
          ),
      ],
    );
  }
}
