/// Application-wide constants, design tokens, and domain enums for Advisight.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Advisight';
  static const String appTagline = 'Smarter Insights, Better Guidance.';
  static const String appFullTitle =
      'Advisight — Sistem Pendukung Keputusan Pembimbing Akademik';
  static const String adminRoleDisplay = 'Admin';
  static const String advisorRoleDisplay = 'Dosen Pembimbing Akademik (PA)';
  static const String advisorShortRoleDisplay = 'Dosen PA';
  static const String studentRoleDisplay = 'Mahasiswa';
  static const String unsupportedRoleDisplay = 'Role Tidak Didukung';

  // Academic domain boundaries (identical to AkademikQ, AkademikFT, AkademikFC)
  static const List<int> attendanceSemesters = [1, 2, 3, 4];
  static const double minGpa = 0.00;
  static const double maxGpa = 4.00;
  static const double minAttendanceScore = 0.0;
  static const double maxAttendanceScore = 100.0;
  static const double minSelfEfficacy = 1.00;
  static const double maxSelfEfficacy = 4.00;

  // Layout & spacing tokens (4px grid)
  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  static const double cardRadius = 16.0;
  static const double inputRadius = 12.0;
  static const double badgeRadius = 999.0;
  static const double maxContentWidth = 1040.0;
  static const double maxFormWidth = 440.0;

  static const String unsupportedRoleForbiddenCode =
      'ROLE_UNSUPPORTED_FORBIDDEN';
  static const String unsupportedRoleRejectedMessage =
      'Akses ditolak. Role akun Anda tidak didukung pada Advisight.';
  static const String advisorEmailUnverifiedCode = 'ADVISOR_EMAIL_UNVERIFIED';
  static const String advisorPendingApprovalCode = 'ADVISOR_PENDING_APPROVAL';
  static const String advisorRejectedCode = 'ADVISOR_REGISTRATION_REJECTED';
  static const String advisorSuspendedCode = 'ADVISOR_ACCOUNT_SUSPENDED';
  static const String studentUnlinkedCode = 'STUDENT_ACCOUNT_UNLINKED';
}

/// Official three-role model for Advisight (`admin`, `advisor`, `student`).
///
/// Any legacy or unrecognized backend role (including `interviewer`) maps
/// strictly to [AppUserRole.unsupported] and fails closed.
enum AppUserRole {
  admin('admin'),
  advisor('advisor'),
  student('student'),
  unsupported('unsupported');

  const AppUserRole(this.dbValue);
  final String dbValue;

  String get displayLabel {
    switch (this) {
      case AppUserRole.admin:
        return AppConstants.adminRoleDisplay;
      case AppUserRole.advisor:
        return AppConstants.advisorRoleDisplay;
      case AppUserRole.student:
        return AppConstants.studentRoleDisplay;
      case AppUserRole.unsupported:
        return AppConstants.unsupportedRoleDisplay;
    }
  }

  bool get isSupported => this != AppUserRole.unsupported;

  static AppUserRole fromDb(String? value) {
    final normalized = value?.trim().toLowerCase() ?? '';
    switch (normalized) {
      case 'admin':
        return AppUserRole.admin;
      case 'advisor':
        return AppUserRole.advisor;
      case 'student':
        return AppUserRole.student;
      default:
        return AppUserRole.unsupported;
    }
  }
}

/// Approval lifecycle for self-registered Dosen PA accounts (`public.advisors`).
enum AdvisorApprovalStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED'),
  suspended('SUSPENDED'),
  unknown('UNKNOWN');

  const AdvisorApprovalStatus(this.dbValue);
  final String dbValue;

  static AdvisorApprovalStatus fromDb(String? value) {
    final normalized = value?.trim().toUpperCase() ?? '';
    switch (normalized) {
      case 'PENDING':
        return AdvisorApprovalStatus.pending;
      case 'APPROVED':
        return AdvisorApprovalStatus.approved;
      case 'REJECTED':
        return AdvisorApprovalStatus.rejected;
      case 'SUSPENDED':
        return AdvisorApprovalStatus.suspended;
      default:
        return AdvisorApprovalStatus.unknown;
    }
  }
}

enum ClassType {
  reguler('Reguler'),
  malam('Malam'),
  shift('Shift');

  const ClassType(this.dbValue);
  final String dbValue;

  static ClassType fromDb(String value) {
    return ClassType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => ClassType.reguler,
    );
  }
}

enum AssessmentStatus {
  draft('DRAFT'),
  submitted('SUBMITTED'),
  locked('LOCKED');

  const AssessmentStatus(this.dbValue);
  final String dbValue;

  bool get isSubmittedOrLocked => this == submitted || this == locked;

  static AssessmentStatus fromDb(String value) {
    return AssessmentStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AssessmentStatus.draft,
    );
  }
}

enum AttendanceStatus {
  notStarted('NOT_STARTED', 'Belum Diisi'),
  inProgress('IN_PROGRESS', 'Sebagian'),
  complete('COMPLETE', 'Lengkap');

  const AttendanceStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AttendanceStatus fromDb(String value) {
    return AttendanceStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AttendanceStatus.notStarted,
    );
  }
}
