import '../../../../core/constants/app_constants.dart';

/// Authenticated Advisight user profile (`public.profiles` + optional role state).
///
/// Supports strictly three official roles: `admin`, `advisor` (Dosen PA),
/// and `student` (Mahasiswa). Any legacy or unrecognized role maps to
/// [AppUserRole.unsupported] and fails closed.
class AdvisorProfile {
  const AdvisorProfile({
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
    this.loginNim,
    this.initialPasswordChangeRecommended = false,
    this.passwordChangedAt,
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
  final String? loginNim;
  final bool initialPasswordChangeRecommended;
  final DateTime? passwordChangedAt;

  String get displayRoleLabel => role.displayLabel;

  bool get isAdmin => role == AppUserRole.admin;
  bool get isAdvisor => role == AppUserRole.advisor;
  bool get isStudent => role == AppUserRole.student;
  bool get isUnsupportedRole => role == AppUserRole.unsupported;

  bool get isApprovedAdvisor =>
      isAdvisor &&
      isEmailVerified &&
      approvalStatus == AdvisorApprovalStatus.approved;

  bool get isPendingAdvisor =>
      isAdvisor && approvalStatus == AdvisorApprovalStatus.pending;

  bool get isRejectedAdvisor =>
      isAdvisor && approvalStatus == AdvisorApprovalStatus.rejected;

  bool get isSuspendedAdvisor =>
      isAdvisor && approvalStatus == AdvisorApprovalStatus.suspended;

  bool get isActiveLinkedStudent =>
      isStudent &&
      isStudentAccountActive &&
      linkedRespondentId != null &&
      linkedRespondentId!.trim().isNotEmpty;

  bool get hasAcademicDataAccess =>
      isAdmin || isApprovedAdvisor || isActiveLinkedStudent;

  AdvisorProfile copyWith({
    String? id,
    String? fullName,
    AppUserRole? role,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? email,
    String? rawRole,
    bool? isEmailVerified,
    AdvisorApprovalStatus? approvalStatus,
    String? rejectionReason,
    String? identityNote,
    Set<String>? assignedRespondentIds,
    String? linkedRespondentId,
    bool? isStudentAccountActive,
    String? loginNim,
    bool? initialPasswordChangeRecommended,
    DateTime? passwordChangedAt,
  }) {
    return AdvisorProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      email: email ?? this.email,
      rawRole: rawRole ?? this.rawRole,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      identityNote: identityNote ?? this.identityNote,
      assignedRespondentIds:
          assignedRespondentIds ?? this.assignedRespondentIds,
      linkedRespondentId: linkedRespondentId ?? this.linkedRespondentId,
      isStudentAccountActive:
          isStudentAccountActive ?? this.isStudentAccountActive,
      loginNim: loginNim ?? this.loginNim,
      initialPasswordChangeRecommended:
          initialPasswordChangeRecommended ??
          this.initialPasswordChangeRecommended,
      passwordChangedAt: passwordChangedAt ?? this.passwordChangedAt,
    );
  }
}
