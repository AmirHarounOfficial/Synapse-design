import 'document.dart';
import 'dose_administration.dart';
import 'medication_dose.dart';

/// A school medication, matching `MedicationResource`.
///
/// Jordan rules: the parent approves (authorises) the medication and attaches
/// the doctor's prescription; the nurse checks the prescription and approves
/// it; only then can a dose be given ([canBeGiven]).
class Medication {
  const Medication({
    required this.id,
    required this.studentId,
    required this.name,
    this.nameAr,
    this.dosage,
    this.route,
    this.instructions,
    this.status,
    this.awaiting,
    this.canBeGiven = false,
    this.prescribedBy,
    this.createdBy,
    this.parentAuthorizedBy,
    this.parentAuthorizedAt,
    this.prescriptionDocumentId,
    this.prescription,
    this.approvedBy,
    this.approvedAt,
    this.declinedReason,
    this.suspendedBy,
    this.suspendedAt,
    this.suspendedReason,
    this.supplyCount,
    this.lowSupplyThreshold,
    this.startDate,
    this.endDate,
    this.doses = const [],
    this.administrations = const [],
  });

  final int id;
  final int studentId;
  final String name;
  final String? nameAr;
  final String? dosage;
  final String? route;
  final String? instructions;

  /// pending | approved | active | declined | suspended
  final String? status;

  /// While pending: 'parent' (waiting for the parent's approval) or 'nurse'
  /// (waiting for the nurse to check the prescription).
  final String? awaiting;
  final bool canBeGiven;
  final String? prescribedBy;
  final int? createdBy;
  final int? parentAuthorizedBy;
  final String? parentAuthorizedAt; // ISO-8601
  final int? prescriptionDocumentId;
  final Document? prescription;
  final int? approvedBy;
  final String? approvedAt; // ISO-8601
  final String? declinedReason;
  final int? suspendedBy;
  final String? suspendedAt;
  final String? suspendedReason;
  final int? supplyCount;
  final int? lowSupplyThreshold;
  final String? startDate; // yyyy-MM-dd
  final String? endDate; // yyyy-MM-dd
  final List<MedicationDose> doses;
  final List<DoseAdministration> administrations;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved' || status == 'active';
  bool get isDeclined => status == 'declined';
  bool get isSuspended => status == 'suspended';
  bool get awaitsParent => isPending && awaiting == 'parent';
  bool get awaitsNurse => isPending && awaiting == 'nurse';
  bool get parentAuthorized => parentAuthorizedAt != null;
  bool get hasPrescription => prescriptionDocumentId != null;

  /// Whether the supply is at or below its configured low-supply threshold.
  bool get isLowSupply {
    final count = supplyCount;
    final threshold = lowSupplyThreshold;
    if (count == null || threshold == null) return false;
    return count <= threshold;
  }

  /// "Name dosage" for display (e.g. "Salbutamol inhaler 2 puffs").
  String get displayName => (dosage == null || dosage!.isEmpty) ? name : '$name $dosage';

  factory Medication.fromJson(Map<String, dynamic> j) {
    final rx = j['prescription'];
    return Medication(
      id: (j['id'] as num).toInt(),
      studentId: (j['student_id'] as num?)?.toInt() ?? 0,
      name: j['name'] as String? ?? '',
      nameAr: j['name_ar'] as String?,
      dosage: j['dosage'] as String?,
      route: j['route'] as String?,
      instructions: j['instructions'] as String?,
      status: j['status'] as String?,
      awaiting: j['awaiting'] as String?,
      canBeGiven: j['can_be_given'] as bool? ?? false,
      prescribedBy: j['prescribed_by'] as String?,
      createdBy: (j['created_by'] as num?)?.toInt(),
      parentAuthorizedBy: (j['parent_authorized_by'] as num?)?.toInt(),
      parentAuthorizedAt: j['parent_authorized_at'] as String?,
      prescriptionDocumentId: (j['prescription_document_id'] as num?)?.toInt(),
      prescription: rx is Map<String, dynamic> ? Document.fromJson(rx) : null,
      approvedBy: (j['approved_by'] as num?)?.toInt(),
      approvedAt: j['approved_at'] as String?,
      declinedReason: j['declined_reason'] as String?,
      suspendedBy: (j['suspended_by'] as num?)?.toInt(),
      suspendedAt: j['suspended_at'] as String?,
      suspendedReason: j['suspended_reason'] as String?,
      supplyCount: (j['supply_count'] as num?)?.toInt(),
      lowSupplyThreshold: (j['low_supply_threshold'] as num?)?.toInt(),
      startDate: j['start_date'] as String?,
      endDate: j['end_date'] as String?,
      doses: (j['doses'] as List? ?? const []).cast<Map<String, dynamic>>().map(MedicationDose.fromJson).toList(),
      administrations: (j['administrations'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(DoseAdministration.fromJson)
          .toList(),
    );
  }
}
