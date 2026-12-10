import 'package:flutter/material.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/bus_boarding_event.dart';
import '../../../data/models/bus_route.dart';
import '../../../data/models/document.dart';
import '../../../data/models/medication.dart';

/// Bilingual labels and colours for the states the parent sees.
typedef Label = ({String text, Color color});

const _amber = SchooKeepColors.warning;
const _green = SchooKeepColors.accent;
const _red = SchooKeepColors.error;
const _grey = SchooKeepColors.textSecondary;
const _blue = Color(0xFF2563EB);

Label medicationState(BuildContext c, Medication m) {
  if (m.awaitsParent) return (text: c.tr(en: 'Needs your approval', ar: 'بانتظار موافقتك'), color: _amber);
  if (m.awaitsNurse) return (text: c.tr(en: "Waiting for the nurse's check", ar: 'بانتظار مراجعة الممرضة'), color: _blue);
  if (m.isPending) return (text: c.tr(en: 'Pending', ar: 'قيد الانتظار'), color: _amber);
  if (m.isApproved) return (text: c.tr(en: 'Active', ar: 'فعّال'), color: _green);
  if (m.isSuspended) return (text: c.tr(en: 'Paused', ar: 'متوقف مؤقتاً'), color: _grey);
  if (m.isDeclined) return (text: c.tr(en: 'Declined', ar: 'مرفوض'), color: _red);
  return (text: m.status ?? '—', color: _grey);
}

String medicationName(BuildContext c, Medication m) =>
    c.isRTL && (m.nameAr?.isNotEmpty ?? false) ? m.nameAr! : m.name;

Label doseStatus(BuildContext c, String? s) => switch (s) {
      'given' => (text: c.tr(en: 'Given', ar: 'أُعطيت'), color: _green),
      'missed' => (text: c.tr(en: 'Missed', ar: 'فائتة'), color: _amber),
      'refused' => (text: c.tr(en: 'Refused by the child', ar: 'رفضها الطفل'), color: _red),
      'conflict' => (text: c.tr(en: 'Not given (conflict)', ar: 'لم تُعطَ (تعارض)'), color: _red),
      _ => (text: c.tr(en: 'Scheduled', ar: 'مجدولة'), color: _grey),
    };

Label documentStatus(BuildContext c, Document d) => switch (d.status) {
      'approved' => (text: c.tr(en: 'Accepted', ar: 'مقبول'), color: _green),
      'rejected' => (text: c.tr(en: 'Rejected', ar: 'مرفوض'), color: _red),
      'incomplete' => (text: c.tr(en: 'Incomplete', ar: 'غير مكتمل'), color: _amber),
      _ => (text: c.tr(en: 'Being reviewed', ar: 'قيد المراجعة'), color: _blue),
    };

/// Documents the parent can upload (server types).
const documentTypes = [
  (value: 'vaccination', en: 'Vaccination record', ar: 'سجل التطعيم'),
  (value: 'medical_report', en: 'Medical report', ar: 'تقرير طبي'),
  (value: 'prescription', en: "Doctor's prescription", ar: 'وصفة طبية'),
  (value: 'insurance_card', en: 'Health insurance card', ar: 'بطاقة التأمين الصحي'),
  (value: 'consent', en: 'Signed consent', ar: 'موافقة موقّعة'),
  (value: 'other', en: 'Other', ar: 'أخرى'),
];

String documentType(BuildContext c, String? type) {
  for (final t in documentTypes) {
    if (t.value == type) return c.tr(en: t.en, ar: t.ar);
  }
  if (type == 'emergency_photo') return c.tr(en: 'Clinic photo', ar: 'صورة من العيادة');
  return c.tr(en: 'Document', ar: 'مستند');
}

/// Days until the document expires (negative when expired), or null.
int? daysToExpiry(Document d) {
  final e = DateTime.tryParse(d.expiryDate ?? '');
  if (e == null) return null;
  final now = DateTime.now();
  return DateTime(e.year, e.month, e.day).difference(DateTime(now.year, now.month, now.day)).inDays;
}

Label consentStatus(BuildContext c, String? s) => switch (s) {
      'approved' => (text: c.tr(en: 'You approved', ar: 'وافقت'), color: _green),
      'declined' => (text: c.tr(en: 'You declined', ar: 'رفضت'), color: _red),
      _ => (text: c.tr(en: 'Waiting for your answer', ar: 'بانتظار ردك'), color: _amber),
    };

String restrictionType(BuildContext c, String type) => switch (type) {
      'sport' => c.tr(en: 'No sport / PE', ar: 'لا رياضة / تربية بدنية'),
      'outdoor' => c.tr(en: 'No outdoor activity', ar: 'لا أنشطة خارجية'),
      'diet' => c.tr(en: 'Diet', ar: 'نظام غذائي'),
      _ => c.tr(en: 'Other limit', ar: 'قيد آخر'),
    };

String pickupMethod(BuildContext c, String m) => switch (m) {
      'parent' => c.tr(en: 'A parent collects the child at school', ar: 'يستلم أحد الوالدين الطفل من المدرسة'),
      'authorized_person' =>
        c.tr(en: 'An authorised person collects the child at school', ar: 'يستلم شخص مخوّل الطفل من المدرسة'),
      'bus' => c.tr(en: 'Goes home on the school bus', ar: 'يعود إلى المنزل بحافلة المدرسة'),
      _ => m,
    };

Label dismissalStatus(BuildContext c, String s) => switch (s) {
      'pending' => (text: c.tr(en: 'Please acknowledge', ar: 'يرجى التأكيد'), color: _amber),
      'acknowledged' => (text: c.tr(en: 'Acknowledged', ar: 'تم التأكيد'), color: _blue),
      'completed' => (text: c.tr(en: 'Child has left', ar: 'غادر الطفل'), color: _green),
      'cancelled' => (text: c.tr(en: 'Cancelled', ar: 'أُلغي'), color: _grey),
      _ => (text: s, color: _grey),
    };

Label busRouteStatus(BuildContext c, BusRoute r) => switch (r.status) {
      'in_progress' => (text: c.tr(en: 'On the road', ar: 'في الطريق'), color: _green),
      'completed' => (text: c.tr(en: 'Trip finished', ar: 'انتهت الرحلة'), color: _grey),
      _ => (text: c.tr(en: 'Not started', ar: 'لم تبدأ'), color: _blue),
    };

String busPeriod(BuildContext c, String? p) => switch (p) {
      'morning' => c.tr(en: 'Morning (to school)', ar: 'صباحاً (إلى المدرسة)'),
      'afternoon' => c.tr(en: 'Afternoon (home)', ar: 'بعد الظهر (إلى المنزل)'),
      _ => p ?? '—',
    };

Label busEvent(BuildContext c, BusBoardingEvent e) => switch (e.status) {
      'boarded' => (text: c.tr(en: 'Got on the bus', ar: 'صعد إلى الحافلة'), color: _green),
      'deboarded' => (text: c.tr(en: 'Got off the bus', ar: 'نزل من الحافلة'), color: _blue),
      'absent' => (text: c.tr(en: 'Marked absent', ar: 'سُجّل غائباً'), color: _red),
      _ => (text: c.tr(en: 'Waiting', ar: 'بالانتظار'), color: _grey),
    };

// ---- Concern reports ----

const concernLocations = [
  (value: 'classroom', en: 'Classroom', ar: 'الصف'),
  (value: 'hallway', en: 'Hallway', ar: 'الممر'),
  (value: 'playground', en: 'Playground', ar: 'الساحة'),
  (value: 'bus', en: 'School bus', ar: 'حافلة المدرسة'),
  (value: 'bus_stop', en: 'Bus stop', ar: 'موقف الحافلة'),
  (value: 'online', en: 'Online', ar: 'عبر الإنترنت'),
  (value: 'outside_school', en: 'Outside school', ar: 'خارج المدرسة'),
  (value: 'other', en: 'Other', ar: 'مكان آخر'),
];

const concernCategories = [
  (value: 'bullying', en: 'Bullying', ar: 'تنمّر'),
  (value: 'verbal_slur', en: 'Insults or name-calling', ar: 'إهانات أو ألقاب مسيئة'),
  (value: 'exclusion', en: 'Being left out', ar: 'إقصاء'),
  (value: 'harassment', en: 'Harassment', ar: 'تحرّش أو مضايقة'),
  (value: 'physical', en: 'Physical harm', ar: 'أذى جسدي'),
  (value: 'religious_ethnic_bias', en: 'Discrimination', ar: 'تمييز'),
  (value: 'other', en: 'Other', ar: 'أخرى'),
];

const concernSeverities = [
  (value: 'low', en: 'Low', ar: 'منخفضة'),
  (value: 'medium', en: 'Medium', ar: 'متوسطة'),
  (value: 'high', en: 'High', ar: 'عالية'),
  (value: 'critical', en: 'Urgent', ar: 'عاجلة'),
];

String optionLabel(BuildContext c, List<({String value, String en, String ar})> options, String value) {
  for (final o in options) {
    if (o.value == value) return c.tr(en: o.en, ar: o.ar);
  }
  return value;
}

Label concernStatus(BuildContext c, String s) => switch (s) {
      'submitted' => (text: c.tr(en: 'Sent to the nurse', ar: 'أُرسل إلى الممرضة'), color: _blue),
      'under_review' => (text: c.tr(en: 'Being looked into', ar: 'قيد المتابعة'), color: _amber),
      'action_plan_active' => (text: c.tr(en: 'Action plan in place', ar: 'خطة عمل قيد التنفيذ'), color: _green),
      'resolved' => (text: c.tr(en: 'Resolved', ar: 'تمت المعالجة'), color: _grey),
      _ => (text: s, color: _grey),
    };

// ---- How a medication is taken ----

const medicationRoutes = [
  (value: 'oral', en: 'By mouth', ar: 'عن طريق الفم'),
  (value: 'inhaled', en: 'Inhaler', ar: 'استنشاق'),
  (value: 'topical', en: 'On the skin', ar: 'موضعي على الجلد'),
  (value: 'drops', en: 'Drops (eye / ear / nose)', ar: 'قطرات (عين / أذن / أنف)'),
  (value: 'intramuscular', en: 'Injection (e.g. adrenaline pen)', ar: 'حقن (مثل قلم الأدرينالين)'),
  (value: 'other', en: 'Other', ar: 'أخرى'),
];
