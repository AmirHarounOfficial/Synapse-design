import 'package:flutter/material.dart';

import '../../../core/localization/l10n_ext.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/medication.dart';
import 'nurse_ui.dart';

/// Colour and label for where a medication is in the hand-off.
({String label, Color color}) medicationState(BuildContext context, Medication m) {
  if (m.awaitsParent) {
    return (label: context.tr(en: 'Waiting for parent', ar: 'بانتظار ولي الأمر'), color: SchooKeepColors.warning);
  }
  if (m.awaitsNurse) {
    return (label: context.tr(en: 'Waiting for your check', ar: 'بانتظار مراجعتك'), color: SchooKeepColors.secondary);
  }
  if (m.isApproved) return (label: context.tr(en: 'Active', ar: 'فعّال'), color: SchooKeepColors.accent);
  if (m.isSuspended) return (label: context.tr(en: 'Paused', ar: 'موقوف مؤقتاً'), color: SchooKeepColors.textSecondary);
  if (m.isDeclined) return (label: context.tr(en: 'Declined', ar: 'مرفوض'), color: SchooKeepColors.error);
  return (label: context.tr(en: 'Pending', ar: 'قيد الانتظار'), color: SchooKeepColors.warning);
}

class MedicationStateChip extends StatelessWidget {
  const MedicationStateChip(this.medication, {super.key});

  final Medication medication;

  @override
  Widget build(BuildContext context) {
    final s = medicationState(context, medication);
    return NurseChip(s.label, color: s.color);
  }
}

/// Dose times of a medication as "08:00, 12:00".
String medicationTimes(Medication m) =>
    m.doses.map((d) => d.scheduledTime).whereType<String>().where((t) => t.isNotEmpty).join(', ');
