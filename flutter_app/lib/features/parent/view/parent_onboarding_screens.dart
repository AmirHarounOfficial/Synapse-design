import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/auth/session.dart';
import '../../../core/constants/jo_tokens.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/localization/l10n_ext.dart';
import '../../../core/localization/locale_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/auth_user.dart';
import '../../auth/data/auth_repository.dart';
import '../widgets/load_cubit.dart';
import '../widgets/parent_ui.dart';
import 'parent_document_upload_screen.dart';
import 'parent_pickups_screen.dart';

/// The invitation being used, kept between the onboarding steps.
abstract final class OnboardingDraft {
  static String? code;
  static Map<String, dynamic>? invitation;

  static void clear() {
    code = null;
    invitation = null;
  }
}

/// Steps after the code: 1 account, 2 privacy, 3 emergency consent,
/// 4 documents, 5 pickups.
const _totalSteps = 5;

/// Shared frame: back button, step bar, scrolling body and a bottom bar.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.children,
    this.step,
    this.onBack,
    this.bottom,
    this.scroll = true,
  });

  final String title;
  final int? step;
  final VoidCallback? onBack;
  final List<Widget> children;
  final Widget? bottom;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    return SchooKeepScaffold(
      title: title,
      onBack: onBack,
      scrollable: false,
      showAiButton: false,
      actions: [
        TextButton(
          onPressed: () => context.read<LocaleCubit>().toggleLanguage(),
          child: Text(context.isRTL ? 'English' : 'العربية'),
        ),
      ],
      bottomBar: bottom == null
          ? null
          : Container(
              color: SchooKeepColors.surface,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: SafeArea(top: false, child: bottom!),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (step != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(en: 'Step $step of $_totalSteps', ar: 'الخطوة $step من $_totalSteps'),
                    style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: step! / _totalSteps,
                    color: SchooKeepColors.primary,
                    backgroundColor: SchooKeepColors.border,
                    minHeight: 4,
                  ),
                ],
              ),
            ),
          Expanded(
            child: scroll
                ? ListView(padding: const EdgeInsets.all(16), children: children)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Shown on the signed-in steps when nobody is signed in (for example after
/// the app was restarted in the middle of onboarding).
class _NeedsAccount extends StatelessWidget {
  const _NeedsAccount();

  @override
  Widget build(BuildContext context) => _Frame(
        title: context.tr(en: 'Join your school', ar: 'الانضمام إلى مدرستك'),
        children: [
          EmptyState(
            icon: LucideIcons.lock,
            title: context.tr(en: 'Please sign in or start again', ar: 'يرجى تسجيل الدخول أو البدء من جديد'),
            action: Column(
              children: [
                SchooKeepButton(
                  label: context.tr(en: 'Enter the school code', ar: 'إدخال رمز المدرسة'),
                  onPressed: () => context.go('/parent/onboarding/code'),
                ),
                const SizedBox(height: 8),
                SchooKeepButton(
                  label: context.tr(en: 'Sign in', ar: 'تسجيل الدخول'),
                  variant: SchooKeepButtonVariant.outline,
                  onPressed: () => context.go('/login'),
                ),
              ],
            ),
          ),
        ],
      );
}

// ---- Code ----

/// `/parent/onboarding/code`: the invitation code the school nurse gave.
class ParentOnboardingCodeScreen extends StatefulWidget {
  const ParentOnboardingCodeScreen({super.key});

  @override
  State<ParentOnboardingCodeScreen> createState() => _ParentOnboardingCodeScreenState();
}

class _ParentOnboardingCodeScreenState extends State<ParentOnboardingCodeScreen> {
  late final _code = TextEditingController(text: OnboardingDraft.code);
  Map<String, dynamic>? _info = OnboardingDraft.invitation;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final info = await sl<AuthRepository>().verifyInvitation(code);
      OnboardingDraft.code = code;
      OnboardingDraft.invitation = info;
      if (mounted) setState(() => _info = info);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    final info = _info;
    final school = info == null
        ? null
        : (context.isRTL ? (info['school_name_ar'] ?? info['school_name']) : info['school_name']) as String?;
    return _Frame(
      title: context.tr(en: 'Join your school', ar: 'الانضمام إلى مدرستك'),
      onBack: () => context.go(Session.user == null ? '/login' : '/parent/app/profile'),
      bottom: info == null
          ? SchooKeepButton(
              label: _busy ? context.tr(en: 'Checking…', ar: 'جارٍ التحقق…') : context.tr(en: 'Check the code', ar: 'التحقق من الرمز'),
              enabled: !_busy,
              onPressed: _busy ? null : _verify,
            )
          : SchooKeepButton(
              label: context.tr(en: 'Continue', ar: 'متابعة'),
              onPressed: () => context.go('/parent/onboarding/account'),
            ),
      children: [
        const Icon(LucideIcons.ticket, size: 48, color: SchooKeepColors.primary),
        const SizedBox(height: 12),
        Text(
          context.tr(en: 'Enter the code from the school nurse', ar: 'أدخل الرمز الذي أعطتك إياه ممرضة المدرسة'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          context.tr(
            en: 'Each child has their own code. It links your account to your child at the school.',
            ar: 'لكل طفل رمز خاص به يربط حسابك بطفلك في المدرسة.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: SchooKeepColors.textSecondary),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _code,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          textDirection: TextDirection.ltr,
          maxLength: 16,
          style: const TextStyle(fontSize: 22, letterSpacing: 4, fontWeight: FontWeight.w700),
          onChanged: (_) {
            if (_info != null || _error != null) {
              setState(() {
                _info = null;
                _error = null;
              });
            }
          },
          onSubmitted: (_) => _verify(),
          decoration: fieldDecoration(context.tr(en: 'School code', ar: 'رمز المدرسة')),
        ),
        if (_error != null) NoticeBox(icon: LucideIcons.alertCircle, color: SchooKeepColors.error, text: _error!),
        if (info != null)
          SchooKeepCard(
            borderColor: SchooKeepColors.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.checkCircle, color: SchooKeepColors.accent),
                    const SizedBox(width: 8),
                    Text(context.tr(en: 'Code accepted', ar: 'تم قبول الرمز'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                InfoLine(LucideIcons.school, school ?? ''),
                InfoLine(
                  LucideIcons.user,
                  context.tr(
                    en: 'Child: ${info['student_first_name'] ?? ''}',
                    ar: 'الطفل: ${info['student_first_name'] ?? ''}',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr(
                    en: 'Not your child? Do not continue; contact the school nurse.',
                    ar: 'ليس طفلك؟ لا تتابع وتواصل مع ممرضة المدرسة.',
                  ),
                  style: const TextStyle(fontSize: 12, color: SchooKeepColors.textSecondary),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ---- Account ----

/// `/parent/onboarding/account`: creates the parent account with the code and
/// signs in. A parent who already has an account enters its email and
/// password and the child is added to it.
class ParentOnboardingAccountScreen extends StatefulWidget {
  const ParentOnboardingAccountScreen({super.key});

  @override
  State<ParentOnboardingAccountScreen> createState() => _ParentOnboardingAccountScreenState();
}

class _ParentOnboardingAccountScreenState extends State<ParentOnboardingAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _existing = Session.user;
  late final _name = TextEditingController(text: _existing?.name ?? OnboardingDraft.invitation?['name'] as String?);
  late final _email = TextEditingController(text: _existing?.email ?? OnboardingDraft.invitation?['email'] as String?);
  late final _phone = TextEditingController(text: _existing?.phone);
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final before = ParentChildren.all.map((c) => c.id).toSet();
    final lang = context.read<LocaleCubit>().state.languageCode;
    try {
      final user = await sl<AuthRepository>().acceptInvitation(
        code: OnboardingDraft.code!,
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        phone: _phone.text.trim().isEmpty ? null : Validators.normalizeJordanMobile(_phone.text),
        locale: lang,
      );
      final added = user.children.where((c) => !before.contains(c.id)).toList();
      if (added.isNotEmpty) ParentChildren.select(added.first.id);
      if (mounted) context.go('/parent/onboarding/privacy');
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    if (OnboardingDraft.code == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/parent/onboarding/code');
      });
      return const SizedBox.shrink();
    }
    final existing = _existing != null;
    String? required(String? v) => (v == null || v.trim().isEmpty) ? context.trRead(en: 'Required', ar: 'مطلوب') : null;
    return _Frame(
      title: existing
          ? context.tr(en: 'Add the child to your account', ar: 'إضافة الطفل إلى حسابك')
          : context.tr(en: 'Create your account', ar: 'إنشاء حسابك'),
      step: 1,
      onBack: () => context.go('/parent/onboarding/code'),
      bottom: SchooKeepButton(
        label: _busy
            ? context.tr(en: 'Please wait…', ar: 'يرجى الانتظار…')
            : existing
                ? context.tr(en: 'Add the child', ar: 'إضافة الطفل')
                : context.tr(en: 'Create account', ar: 'إنشاء الحساب'),
        enabled: !_busy,
        onPressed: _busy ? null : _submit,
      ),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (existing)
                NoticeBox(
                  icon: LucideIcons.info,
                  text: context.tr(
                    en: 'You are signed in. Enter your current password to add ${OnboardingDraft.invitation?['student_first_name'] ?? 'the child'} to this account.',
                    ar: 'أنت مسجّل الدخول. أدخل كلمة المرور الحالية لإضافة ${OnboardingDraft.invitation?['student_first_name'] ?? 'الطفل'} إلى هذا الحساب.',
                  ),
                )
              else
                NoticeBox(
                  icon: LucideIcons.info,
                  text: context.tr(
                    en: 'Already have a SchooKeep account for another child? Use the same email and password.',
                    ar: 'لديك حساب سكوكيب لطفل آخر؟ استخدم البريد الإلكتروني وكلمة المرور نفسيهما.',
                  ),
                ),
              TextFormField(
                controller: _name,
                enabled: !existing,
                validator: required,
                decoration: fieldDecoration(context.tr(en: 'Your full name', ar: 'اسمك الكامل')),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                enabled: !existing,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                validator: (v) => (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
                    ? context.trRead(en: 'Enter a valid email', ar: 'أدخل بريداً إلكترونياً صحيحاً')
                    : null,
                decoration: fieldDecoration(context.tr(en: 'Email', ar: 'البريد الإلكتروني')),
              ),
              if (!existing) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? context.trRead(en: 'Required', ar: 'مطلوب')
                      : Validators.isValidJordanMobile(v)
                          ? null
                          : context.trRead(en: 'Enter a Jordanian mobile (07X XXX XXXX)', ar: 'أدخل رقم هاتف أردني (07X XXX XXXX)'),
                  decoration: fieldDecoration(
                    context.tr(en: 'Mobile number', ar: 'رقم الهاتف المحمول'),
                    hint: JoTokens.phoneHint,
                    prefix: const Icon(LucideIcons.phone, size: 18),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: !_show,
                validator: (v) => (v == null || v.length < 8)
                    ? context.trRead(en: 'At least 8 characters', ar: '8 أحرف على الأقل')
                    : null,
                decoration: fieldDecoration(
                  existing ? context.tr(en: 'Your current password', ar: 'كلمة المرور الحالية') : context.tr(en: 'Password', ar: 'كلمة المرور'),
                ).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _show = !_show),
                    icon: Icon(_show ? LucideIcons.eyeOff : LucideIcons.eye, size: 18),
                  ),
                ),
              ),
              if (!existing) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  obscureText: !_show,
                  validator: (v) => v != _password.text ? context.trRead(en: 'Does not match', ar: 'غير متطابقة') : null,
                  decoration: fieldDecoration(context.tr(en: 'Repeat the password', ar: 'أعد كتابة كلمة المرور')),
                ),
                SectionTitle(context.tr(en: 'App language', ar: 'لغة التطبيق')),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ar', label: Text('العربية')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {context.languageCode},
                  onSelectionChanged: (s) {
                    if (s.first != context.read<LocaleCubit>().state.languageCode) {
                      context.read<LocaleCubit>().toggleLanguage();
                    }
                  },
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                NoticeBox(icon: LucideIcons.alertCircle, color: SchooKeepColors.error, text: _error!),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ---- Privacy ----

/// `/parent/onboarding/privacy` (`?review=1` to read it again from the profile).
class ParentOnboardingPrivacyScreen extends StatefulWidget {
  const ParentOnboardingPrivacyScreen({super.key, this.review = false});

  final bool review;

  @override
  State<ParentOnboardingPrivacyScreen> createState() => _ParentOnboardingPrivacyScreenState();
}

class _ParentOnboardingPrivacyScreenState extends State<ParentOnboardingPrivacyScreen> {
  bool _agree = false;
  bool _saving = false;

  Future<void> _accept() async {
    setState(() => _saving = true);
    try {
      await sl<AuthRepository>().acceptPrivacy();
      if (mounted) context.go('/parent/onboarding/emergency-consent');
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    if (!widget.review && Session.user == null) return const _NeedsAccount();
    final points = [
      (
        LucideIcons.database,
        context.tr(en: 'What is kept', ar: 'ما الذي يُحفظ'),
        context.tr(
          en: 'Your child\'s health record (allergies, medications, doses, clinic visits), documents you upload, the people allowed to collect your child, bus boarding times and your messages with the school.',
          ar: 'السجل الصحي لطفلك (الحساسية والأدوية والجرعات وزيارات العيادة) والمستندات التي ترفعها والأشخاص المخوّلون باستلام طفلك وأوقات صعود الحافلة ورسائلك مع المدرسة.',
        ),
      ),
      (
        LucideIcons.users,
        context.tr(en: 'Who sees it', ar: 'من يطّلع عليها'),
        context.tr(
          en: 'The school nurse sees your child\'s health and pickup information. The bus driver sees only what is needed for the trip. Other parents never see your child\'s data.',
          ar: 'تطّلع ممرضة المدرسة على المعلومات الصحية ومعلومات الاستلام لطفلك. يرى سائق الحافلة ما يلزم للرحلة فقط. لا يرى أولياء الأمور الآخرون بيانات طفلك أبداً.',
        ),
      ),
      (
        LucideIcons.target,
        context.tr(en: 'Why', ar: 'لماذا'),
        context.tr(
          en: 'Only to look after your child\'s health and safety at school and on the school bus.',
          ar: 'فقط لرعاية صحة طفلك وسلامته في المدرسة وفي حافلة المدرسة.',
        ),
      ),
      (
        LucideIcons.userCheck,
        context.tr(en: 'Your rights', ar: 'حقوقك'),
        context.tr(
          en: 'You can see the data in this app, ask the school nurse to correct it, and withdraw your consent by contacting the school. Some health records may have to be kept by law.',
          ar: 'يمكنك الاطلاع على البيانات في هذا التطبيق، وطلب تصحيحها من ممرضة المدرسة، وسحب موافقتك بالتواصل مع المدرسة. قد يلزم القانون الاحتفاظ ببعض السجلات الصحية.',
        ),
      ),
    ];
    return _Frame(
      title: context.tr(en: 'Your data and privacy', ar: 'بياناتك وخصوصيتك'),
      step: widget.review ? null : 2,
      onBack: widget.review ? () => context.pop() : null,
      bottom: widget.review
          ? null
          : SchooKeepButton(
              label: context.tr(en: 'I agree and continue', ar: 'أوافق وأتابع'),
              enabled: _agree && !_saving,
              onPressed: _agree && !_saving ? _accept : null,
            ),
      children: [
        NoticeBox(
          icon: LucideIcons.scale,
          text: context.tr(
            en: 'SchooKeep handles personal data under the Jordanian ${JoTokens.dataProtectionLaw}. Health data is sensitive data and gets extra protection.',
            ar: 'يعالج سكوكيب البيانات الشخصية وفق ${JoTokens.dataProtectionLawAr} الأردني. البيانات الصحية بيانات حساسة وتحظى بحماية إضافية.',
          ),
        ),
        for (final (icon, title, text) in points)
          SchooKeepCard(
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: SchooKeepColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(text, style: const TextStyle(height: 1.4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (!widget.review)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _agree,
            onChanged: (v) => setState(() => _agree = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.tr(
              en: 'I have read this and agree that the school processes my child\'s data for these purposes.',
              ar: 'قرأت ما سبق وأوافق على معالجة المدرسة لبيانات طفلي لهذه الأغراض.',
            )),
          ),
      ],
    );
  }
}

// ---- Optional steps ----

class _SkipRow extends StatelessWidget {
  const _SkipRow({required this.next, required this.continueLabel});

  final String next;
  final String continueLabel;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: SchooKeepButton(
              label: context.tr(en: 'Skip for now', ar: 'تخطٍّ الآن'),
              variant: SchooKeepButtonVariant.outline,
              onPressed: () => context.go(next),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: SchooKeepButton(label: continueLabel, onPressed: () => context.go(next))),
        ],
      );
}

/// `/parent/onboarding/emergency-consent`: how emergency consent works.
class ParentOnboardingConsentScreen extends StatelessWidget {
  const ParentOnboardingConsentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    if (Session.user == null) return const _NeedsAccount();
    return _Frame(
      title: context.tr(en: 'Emergencies', ar: 'حالات الطوارئ'),
      step: 3,
      bottom: _SkipRow(next: '/parent/onboarding/documents', continueLabel: context.tr(en: 'Understood', ar: 'فهمت')),
      children: [
        const Icon(LucideIcons.siren, size: 48, color: SchooKeepColors.error),
        const SizedBox(height: 12),
        SchooKeepCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(en: 'How the school asks for your consent', ar: 'كيف تطلب المدرسة موافقتك'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(context.tr(
                en: '• If your child needs care that requires your consent, the school nurse sends a request to this app. You get a notification and answer Approve or Decline in Health → Consents.\n'
                    '• In a life-threatening emergency the school calls ${JoTokens.emergencyNumber} at once and then calls you.\n'
                    '• Keep your mobile number up to date in Profile so the school can reach you.',
                ar: '• إذا احتاج طفلك إلى رعاية تتطلب موافقتك ترسل ممرضة المدرسة طلباً إلى هذا التطبيق. يصلك إشعار وتجيب بالموافقة أو الرفض من الصحة ← الموافقات.\n'
                    '• في حالة طارئة تهدد الحياة تتصل المدرسة بالرقم ${JoTokens.emergencyNumber} فوراً ثم تتصل بك.\n'
                    '• حدّث رقم هاتفك في الملف الشخصي لتتمكن المدرسة من الوصول إليك.',
              ), style: const TextStyle(height: 1.5)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            en: 'Also tell the nurse about allergies or conditions in Chat if they are not in the health record yet.',
            ar: 'أبلغ الممرضة أيضاً عبر المحادثة عن أي حساسية أو حالة صحية غير مسجلة في السجل الصحي.',
          ),
          style: const TextStyle(color: SchooKeepColors.textSecondary),
        ),
      ],
    );
  }
}

/// `/parent/onboarding/documents`: optional first document.
class ParentOnboardingDocumentsScreen extends StatelessWidget {
  const ParentOnboardingDocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    if (Session.user == null) return const _NeedsAccount();
    return _Frame(
      title: context.tr(en: 'Health documents', ar: 'المستندات الصحية'),
      step: 4,
      scroll: false,
      bottom: _SkipRow(next: '/parent/onboarding/authorized-pickups', continueLabel: context.tr(en: 'Continue', ar: 'متابعة')),
      children: [
        Expanded(
          child: ChildScope(
            builder: (context, child) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  context.tr(
                    en: 'Upload the vaccination record or a medical report now, or later from Health → Documents.',
                    ar: 'ارفع سجل التطعيم أو تقريراً طبياً الآن، أو لاحقاً من الصحة ← المستندات.',
                  ),
                  style: const TextStyle(color: SchooKeepColors.textSecondary),
                ),
                const SizedBox(height: 12),
                _UploadOnce(child: child),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _UploadOnce extends StatefulWidget {
  const _UploadOnce({required this.child});

  final ChildSummary child;

  @override
  State<_UploadOnce> createState() => _UploadOnceState();
}

class _UploadOnceState extends State<_UploadOnce> {
  int _uploaded = 0;
  Key _formKey = UniqueKey();

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_uploaded > 0)
          NoticeBox(
            icon: LucideIcons.checkCircle,
            color: SchooKeepColors.accent,
            text: context.tr(
              en: '$_uploaded uploaded. You can add another one or continue.',
              ar: 'تم رفع $_uploaded. يمكنك إضافة مستند آخر أو المتابعة.',
            ),
          ),
        DocumentUploadForm(
          key: _formKey,
          child: widget.child,
          onUploaded: () => setState(() {
            _uploaded++;
            _formKey = UniqueKey();
          }),
        ),
      ],
    );
  }
}

/// `/parent/onboarding/authorized-pickups`: optional pickup people.
class ParentOnboardingPickupsScreen extends StatelessWidget {
  const ParentOnboardingPickupsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    if (Session.user == null) return const _NeedsAccount();
    return _Frame(
      title: context.tr(en: 'Who may collect your child', ar: 'من يمكنه استلام طفلك'),
      step: 5,
      scroll: false,
      bottom: _SkipRow(next: '/parent/onboarding/complete', continueLabel: context.tr(en: 'Continue', ar: 'متابعة')),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            context.tr(
              en: 'Each person gets a QR code to show to the nurse at the school gate or the bus driver at the stop.',
              ar: 'يحصل كل شخص على رمز QR يعرضه على ممرضة المدرسة عند البوابة أو على سائق الحافلة عند الموقف.',
            ),
            style: const TextStyle(color: SchooKeepColors.textSecondary),
          ),
        ),
        Expanded(child: ChildScope(builder: (context, child) => AuthorizedPersonsList(child: child, compact: true))),
      ],
    );
  }
}

/// `/parent/onboarding/complete`.
class ParentOnboardingCompleteScreen extends StatelessWidget {
  const ParentOnboardingCompleteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    watchLanguage(context);
    if (Session.user == null) return const _NeedsAccount();
    return _Frame(
      title: context.tr(en: 'All set', ar: 'تم الإعداد'),
      bottom: SchooKeepButton(
        label: context.tr(en: 'Open SchooKeep', ar: 'فتح سكوكيب'),
        onPressed: () {
          OnboardingDraft.clear();
          context.go('/parent/app/home');
        },
      ),
      children: [
        const SizedBox(height: 24),
        const Icon(LucideIcons.partyPopper, size: 56, color: SchooKeepColors.primary),
        const SizedBox(height: 16),
        Text(
          context.tr(en: 'Your account is ready', ar: 'حسابك جاهز'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            en: 'You will be told here when the nurse needs your answer, when a dose is given and when the bus picks up your child.',
            ar: 'ستصلك هنا الإشعارات عندما تحتاج الممرضة ردك وعند إعطاء جرعة وعندما تقلّ الحافلة طفلك.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: SchooKeepColors.textSecondary),
        ),
        const SizedBox(height: 16),
        for (final c in ParentChildren.all)
          SchooKeepCard(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(LucideIcons.graduationCap, color: SchooKeepColors.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(childName(context, c), style: const TextStyle(fontWeight: FontWeight.w600))),
              ],
            ),
          ),
      ],
    );
  }
}
