import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/constants/jo_tokens.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/localization/l10n_ext.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/models/parent_account.dart';
import '../../../../data/repositories/school_admin_repository.dart';
import '../widgets/school_widgets.dart';

/// `/nurse/school/details`: name, governorate, contact, logo and Ramadan mode.
class SchoolDetailsScreen extends StatefulWidget {
  const SchoolDetailsScreen({super.key});

  @override
  State<SchoolDetailsScreen> createState() => _SchoolDetailsScreenState();
}

class _SchoolDetailsScreenState extends State<SchoolDetailsScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _logo = TextEditingController();
  String? _region;
  bool _ramadan = false;
  SchoolInfo? _school;
  bool _loading = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
    _logo.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _nameAr, _address, _phone, _logo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(SchoolInfo s) {
    _school = s;
    _name.text = s.name;
    _nameAr.text = s.nameAr ?? '';
    _address.text = s.address ?? '';
    _phone.text = s.phone ?? '';
    _logo.text = s.logoUrl ?? '';
    _region = JoTokens.governorates.any((g) => g.en == s.region) ? s.region : null;
    _ramadan = s.ramadanMode;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await sl<SchoolAdminRepository>().school();
      if (!mounted) return;
      setState(() {
        _fill(s);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = SchoolAdminRepository.messageFor(e);
        });
      }
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    String? orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    try {
      final s = await sl<SchoolAdminRepository>().updateSchool({
        'name': _name.text.trim(),
        'name_ar': orNull(_nameAr),
        'region': _region,
        'address': orNull(_address),
        'phone': orNull(_phone),
        'logo_url': orNull(_logo),
        'ramadan_mode': _ramadan,
      });
      if (!mounted) return;
      setState(() {
        _fill(s);
        _saving = false;
      });
      showSnack(context, context.trRead(en: 'School details saved', ar: 'تم حفظ بيانات المدرسة'));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, SchoolAdminRepository.messageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = context.tr(en: 'School details', ar: 'بيانات المدرسة');
    if (_loading) return SchoolPage(title: title, body: const LoadingBox());
    if (_error != null) return SchoolPage(title: title, body: ErrorBox(message: _error!, onRetry: _load));
    final logo = _logo.text.trim();

    return SchoolPage(
      title: title,
      bottomBar: BottomAction(label: context.tr(en: 'Save', ar: 'حفظ'), icon: LucideIcons.check, busy: _saving, onPressed: _save),
      body: Form(
        key: _form,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: SchooKeepColors.brandGreenLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: SchooKeepColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: logo.startsWith('http')
                      ? Image.network(
                          logo,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => const Icon(LucideIcons.imageOff, color: SchooKeepColors.textSecondary),
                        )
                      : const Icon(LucideIcons.school, size: 32, color: SchooKeepColors.primary),
                ),
              ),
              const SizedBox(height: 16),
              LabeledField(
                label: context.tr(en: 'School name (English)', ar: 'اسم المدرسة (بالإنجليزية)'),
                controller: _name,
                validator: (v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Enter the name', ar: 'أدخل الاسم') : null,
              ),
              LabeledField(
                label: context.tr(en: 'School name (Arabic)', ar: 'اسم المدرسة (بالعربية)'),
                controller: _nameAr,
                textDirection: TextDirection.rtl,
              ),
              LabeledDropdown<String>(
                label: context.tr(en: 'Governorate', ar: 'المحافظة'),
                value: _region,
                items: [
                  for (final g in JoTokens.governorates) DropdownMenuItem(value: g.en, child: Text(context.isRTL ? g.ar : g.en)),
                ],
                onChanged: (v) => setState(() => _region = v),
              ),
              LabeledField(label: context.tr(en: 'Address', ar: 'العنوان'), controller: _address, maxLines: 2),
              LabeledField(
                label: context.tr(en: 'Phone', ar: 'الهاتف'),
                controller: _phone,
                hint: '06 555 0100',
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                validator: (v) => (v == null || v.trim().isEmpty || Validators.isValidJordanPhone(v))
                    ? null
                    : context.trRead(en: 'Enter a Jordanian phone number', ar: 'أدخل رقم هاتف أردنياً'),
              ),
              LabeledField(
                label: context.tr(en: 'Logo address (URL)', ar: 'رابط الشعار'),
                controller: _logo,
                hint: 'https://',
                keyboardType: TextInputType.url,
                textDirection: TextDirection.ltr,
                validator: (v) => (v == null || v.trim().isEmpty || Uri.tryParse(v.trim())?.hasScheme == true)
                    ? null
                    : context.trRead(en: 'Enter a full address starting with https://', ar: 'أدخل رابطاً كاملاً يبدأ بـ https://'),
              ),
              SchooKeepCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _ramadan,
                  activeThumbColor: SchooKeepColors.primary,
                  secondary: const Icon(LucideIcons.moon, color: SchooKeepColors.warning),
                  title: Text(context.tr(en: 'Ramadan mode', ar: 'وضع رمضان')),
                  subtitle: Text(
                    context.tr(
                      en: 'Shows Ramadan reminders in the app, such as checking dose times for fasting students.',
                      ar: 'يعرض تذكيرات رمضان في التطبيق، مثل مراجعة مواعيد الجرعات للطلاب الصائمين.',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                  onChanged: (v) => setState(() => _ramadan = v),
                ),
              ),
              if (_school != null) ...[
                const SizedBox(height: 12),
                Text(
                  context.tr(
                    en: 'Curriculum: ${_school!.curriculum ?? '—'}',
                    ar: 'المنهاج: ${_school!.curriculum ?? '—'}',
                  ),
                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
