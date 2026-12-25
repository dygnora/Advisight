import '../../../../core/constants/app_constants.dart';

/// Represents a Dosen PA account visible in Admin PA Management.
class AdminAdvisorAccount {
  const AdminAdvisorAccount({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.isEmailVerified,
    required this.approvalStatus,
    required this.createdAt,
    this.identityNote,
    this.rejectionReason,
    this.reviewedAt,
    this.approvedAt,
    this.activeStudentCount = 0,
  });

  final String userId;
  final String fullName;
  final String email;
  final bool isEmailVerified;
  final AdvisorApprovalStatus approvalStatus;
  final DateTime createdAt;
  final String? identityNote;
  final String? rejectionReason;
  final DateTime? reviewedAt;
  final DateTime? approvedAt;
  final int activeStudentCount;

  factory AdminAdvisorAccount.fromJson(Map<String, dynamic> json) {
    return AdminAdvisorAccount(
      userId: json['user_id'] as String,
      fullName: (json['full_name'] as String?) ?? '-',
      email: (json['email'] as String?) ?? '-',
      isEmailVerified: (json['is_email_verified'] as bool?) ?? false,
      approvalStatus: AdvisorApprovalStatus.fromDb(
        json['approval_status'] as String?,
      ),
      createdAt: DateTime.parse(json['created_at'] as String),
      identityNote: json['identity_note'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
      approvedAt: json['approved_at'] != null
          ? DateTime.tryParse(json['approved_at'] as String)
          : null,
      activeStudentCount: (json['active_student_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// AkademikQ respondent that does not yet have an Advisight student account.
class UnlinkedRespondentCandidate {
  const UnlinkedRespondentCandidate({
    required this.respondentId,
    required this.respondentCode,
    required this.fullName,
    required this.nim,
    required this.classType,
    required this.cohortYear,
    required this.studyProgramId,
    required this.studyProgramName,
    required this.concentrationId,
    required this.concentrationName,
  });

  final String respondentId;
  final String respondentCode;
  final String fullName;
  final String nim;
  final ClassType classType;
  final int cohortYear;
  final String studyProgramId;
  final String studyProgramName;
  final String concentrationId;
  final String concentrationName;

  factory UnlinkedRespondentCandidate.fromJson(Map<String, dynamic> json) {
    return UnlinkedRespondentCandidate(
      respondentId: json['respondent_id'] as String,
      respondentCode: (json['respondent_code'] as String?) ?? '-',
      fullName: (json['full_name'] as String?) ?? '-',
      nim: (json['nim'] as String?) ?? '-',
      classType: ClassType.fromDb((json['class_type'] as String?) ?? 'Reguler'),
      cohortYear: (json['cohort_year'] as num?)?.toInt() ?? 0,
      studyProgramId: (json['study_program_id'] as String?) ?? '',
      studyProgramName: (json['study_program_name'] as String?) ?? '-',
      concentrationId: (json['concentration_id'] as String?) ?? '',
      concentrationName: (json['concentration_name'] as String?) ?? '-',
    );
  }
}

/// Existing student login account linked 1:1 to a respondent via NIM.
class LinkedStudentAccount {
  const LinkedStudentAccount({
    required this.userId,
    required this.loginNim,
    required this.isActive,
    required this.linkedAt,
    required this.respondentId,
    required this.fullName,
    required this.nim,
    required this.classType,
    required this.cohortYear,
    required this.studyProgramName,
    required this.concentrationName,
    this.initialPasswordChangeRecommended = true,
    this.passwordChangedAt,
  });

  final String userId;
  final String loginNim;
  final bool isActive;
  final DateTime linkedAt;
  final String respondentId;
  final String fullName;
  final String nim;
  final ClassType classType;
  final int cohortYear;
  final String studyProgramName;
  final String concentrationName;
  final bool initialPasswordChangeRecommended;
  final DateTime? passwordChangedAt;

  factory LinkedStudentAccount.fromJson(Map<String, dynamic> json) {
    final nimStr = (json['nim'] as String?) ?? '-';
    final loginNimStr = (json['login_nim'] as String?) ?? nimStr;
    final changedAtRaw = json['password_changed_at'] as String?;
    return LinkedStudentAccount(
      userId: json['user_id'] as String,
      loginNim: loginNimStr,
      isActive: (json['is_active'] as bool?) ?? true,
      linkedAt: DateTime.parse(json['linked_at'] as String),
      respondentId: json['respondent_id'] as String,
      fullName: (json['full_name'] as String?) ?? '-',
      nim: nimStr,
      classType: ClassType.fromDb((json['class_type'] as String?) ?? 'Reguler'),
      cohortYear: (json['cohort_year'] as num?)?.toInt() ?? 0,
      studyProgramName: (json['study_program_name'] as String?) ?? '-',
      concentrationName: (json['concentration_name'] as String?) ?? '-',
      initialPasswordChangeRecommended:
          (json['initial_password_change_recommended'] as bool?) ?? true,
      passwordChangedAt: changedAtRaw != null
          ? DateTime.tryParse(changedAtRaw)
          : null,
    );
  }
}

/// Request sent by Admin to activate one or more student accounts using NIM.
///
/// Never carries a student password; backend Edge Function sets initial
/// credential strictly equal to the respondent NIM string.
class StudentProvisioningRequest {
  const StudentProvisioningRequest({required this.respondentId});

  final String respondentId;
}

class BulkStudentActivationItem {
  const BulkStudentActivationItem({
    required this.respondentId,
    required this.status,
    required this.message,
    this.nim,
    this.fullName,
    this.userId,
  });

  final String respondentId;
  final String status;
  final String message;
  final String? nim;
  final String? fullName;
  final String? userId;

  bool get isActivated => status == 'ACTIVATED';
  bool get isAlreadyLinked => status == 'ALREADY_LINKED';
  bool get isFailed => !isActivated && !isAlreadyLinked;

  factory BulkStudentActivationItem.fromJson(Map<String, dynamic> json) {
    return BulkStudentActivationItem(
      respondentId: (json['respondent_id'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'FAILED',
      message: (json['message'] as String?) ?? '-',
      nim: json['nim'] as String?,
      fullName: json['full_name'] as String?,
      userId: json['user_id'] as String?,
    );
  }
}

class StudentProvisioningResult {
  const StudentProvisioningResult({
    required this.userId,
    required this.respondentId,
    required this.loginNim,
    required this.message,
    this.totalRequested = 1,
    this.activatedCount = 1,
    this.alreadyLinkedCount = 0,
    this.failedCount = 0,
    this.items = const [],
  });

  final String userId;
  final String respondentId;
  final String loginNim;
  final String message;
  final int totalRequested;
  final int activatedCount;
  final int alreadyLinkedCount;
  final int failedCount;
  final List<BulkStudentActivationItem> items;

  factory StudentProvisioningResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['results'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (e) =>
                  BulkStudentActivationItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false)
        : const <BulkStudentActivationItem>[];

    return StudentProvisioningResult(
      userId: (json['user_id'] as String?) ??
          (items.isNotEmpty ? (items.first.userId ?? '') : ''),
      respondentId: (json['respondent_id'] as String?) ??
          (items.isNotEmpty ? items.first.respondentId : ''),
      loginNim: (json['login_nim'] as String?) ??
          (items.isNotEmpty ? (items.first.nim ?? '') : ''),
      message:
          (json['message'] as String?) ??
          'Aktivasi akun mahasiswa berbasis NIM berhasil diproses.',
      totalRequested:
          (json['total_requested'] as num?)?.toInt() ??
          (items.isNotEmpty ? items.length : 1),
      activatedCount: (json['activated_count'] as num?)?.toInt() ?? 1,
      alreadyLinkedCount: (json['already_linked_count'] as num?)?.toInt() ?? 0,
      failedCount: (json['failed_count'] as num?)?.toInt() ?? 0,
      items: items,
    );
  }
}

/// Candidate student row for flexible per-student PA assignment.
class AdminAssignmentCandidate {
  const AdminAssignmentCandidate({
    required this.respondentId,
    required this.respondentCode,
    required this.fullName,
    required this.nim,
    required this.classType,
    required this.cohortYear,
    required this.studyProgramId,
    required this.studyProgramName,
    required this.concentrationId,
    required this.concentrationName,
    this.activeAdvisorId,
    this.activeAdvisorName,
  });

  final String respondentId;
  final String respondentCode;
  final String fullName;
  final String nim;
  final ClassType classType;
  final int cohortYear;
  final String studyProgramId;
  final String studyProgramName;
  final String concentrationId;
  final String concentrationName;
  final String? activeAdvisorId;
  final String? activeAdvisorName;

  bool get hasActiveAdvisor =>
      activeAdvisorId != null && activeAdvisorId!.trim().isNotEmpty;

  factory AdminAssignmentCandidate.fromJson(Map<String, dynamic> json) {
    return AdminAssignmentCandidate(
      respondentId: json['respondent_id'] as String,
      respondentCode: (json['respondent_code'] as String?) ?? '-',
      fullName: (json['full_name'] as String?) ?? '-',
      nim: (json['nim'] as String?) ?? '-',
      classType: ClassType.fromDb((json['class_type'] as String?) ?? 'Reguler'),
      cohortYear: (json['cohort_year'] as num?)?.toInt() ?? 0,
      studyProgramId: (json['study_program_id'] as String?) ?? '',
      studyProgramName: (json['study_program_name'] as String?) ?? '-',
      concentrationId: (json['concentration_id'] as String?) ?? '',
      concentrationName: (json['concentration_name'] as String?) ?? '-',
      activeAdvisorId: json['active_advisor_id'] as String?,
      activeAdvisorName: json['active_advisor_name'] as String?,
    );
  }
}

/// Preserved historical or active PA-student assignment record.
class AdvisorAssignmentHistoryItem {
  const AdvisorAssignmentHistoryItem({
    required this.assignmentId,
    required this.advisorId,
    required this.advisorName,
    required this.respondentId,
    required this.studentName,
    required this.studentNim,
    required this.classType,
    required this.concentrationName,
    required this.isActive,
    required this.assignedAt,
    this.endedAt,
    this.assignedByName,
    this.note,
  });

  final String assignmentId;
  final String advisorId;
  final String advisorName;
  final String respondentId;
  final String studentName;
  final String studentNim;
  final ClassType classType;
  final String concentrationName;
  final bool isActive;
  final DateTime assignedAt;
  final DateTime? endedAt;
  final String? assignedByName;
  final String? note;

  factory AdvisorAssignmentHistoryItem.fromJson(Map<String, dynamic> json) {
    return AdvisorAssignmentHistoryItem(
      assignmentId: json['id'] as String,
      advisorId: json['advisor_id'] as String,
      advisorName: (json['advisor_name'] as String?) ?? '-',
      respondentId: json['respondent_id'] as String,
      studentName: (json['student_name'] as String?) ?? '-',
      studentNim: (json['student_nim'] as String?) ?? '-',
      classType: ClassType.fromDb((json['class_type'] as String?) ?? 'Reguler'),
      concentrationName: (json['concentration_name'] as String?) ?? '-',
      isActive: (json['is_active'] as bool?) ?? false,
      assignedAt: DateTime.parse(json['assigned_at'] as String),
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'] as String)
          : null,
      assignedByName: json['assigned_by_name'] as String?,
      note: json['assignment_note'] as String?,
    );
  }
}
