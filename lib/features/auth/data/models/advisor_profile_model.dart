import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/advisor_profile.dart';

/// Data transfer model for `public.profiles` enriched with optional
/// `public.advisors`, `public.student_accounts`, and active assignment metadata.
class AdvisorProfileModel {
  const AdvisorProfileModel({
    required this.id,
    required this.fullName,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
    this.email,
    this.rawRole,
    this.isEmailVerified = true,
    this.approvalStatus,
    this.rejectionReason,
    this.identityNote,
    this.assignedRespondentIds,
    this.linkedRespondentId,
    this.isStudentAccountActive = false,
  });

  final String id;
  final String fullName;
  final AppUserRole role;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? email;
  final String? rawRole;
  final bool isEmailVerified;
  final AdvisorApprovalStatus? approvalStatus;
  final String? rejectionReason;
  final String? identityNote;
  final Set<String>? assignedRespondentIds;
  final String? linkedRespondentId;
  final bool isStudentAccountActive;

  factory AdvisorProfileModel.fromJson(
    Map<String, dynamic> json, {
    String? email,
    bool isEmailVerified = true,
    AdvisorApprovalStatus? approvalStatus,
    String? rejectionReason,
    String? identityNote,
    Set<String>? assignedRespondentIds,
    String? linkedRespondentId,
    bool isStudentAccountActive = false,
  }) {
    final rawRole = json['role'] as String?;
    return AdvisorProfileModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      role: AppUserRole.fromDb(rawRole),
      rawRole: rawRole,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      email: email,
      isEmailVerified: isEmailVerified,
      approvalStatus: approvalStatus,
      rejectionReason: rejectionReason,
      identityNote: identityNote,
      assignedRespondentIds: assignedRespondentIds,
      linkedRespondentId: linkedRespondentId,
      isStudentAccountActive: isStudentAccountActive,
    );
  }

  AdvisorProfile toEntity() {
    return AdvisorProfile(
      id: id,
      fullName: fullName,
      role: role,
      createdAt: createdAt,
      updatedAt: updatedAt,
      email: email,
      rawRole: rawRole,
      isEmailVerified: isEmailVerified,
      approvalStatus: approvalStatus,
      rejectionReason: rejectionReason,
      identityNote: identityNote,
      assignedRespondentIds: assignedRespondentIds,
      linkedRespondentId: linkedRespondentId,
      isStudentAccountActive: isStudentAccountActive,
    );
  }
}
