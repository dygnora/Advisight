/// Application-wide constants, design tokens, and domain enums for Advisight.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Advisight';
  static const String appTagline = 'Smarter Insights, Better Guidance.';
  static const String appFullTitle =
      'Advisight — Sistem Pendukung Keputusan Pembimbing Akademik';
  static const String advisorRoleDisplay = 'Dosen Pembimbing Akademik (PA)';
  static const String advisorShortRoleDisplay = 'Dosen PA';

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

  static const String interviewerRoleForbiddenCode =
      'ROLE_INTERVIEWER_FORBIDDEN';
  static const String interviewerRoleRejectedMessage =
      'Akses ditolak. Akun interviewer tidak diizinkan mengakses Advisight pada mode Admin-only.';
}

/// Maps backend `public.profiles.role` values without exposing administrative
/// or interviewer terminology in the primary PA interface.
enum AdvisorBackendRole {
  admin('admin'),
  interviewer('interviewer');

  const AdvisorBackendRole(this.dbValue);
  final String dbValue;

  String get advisorDisplayLabel => AppConstants.advisorRoleDisplay;

  /// Only accounts with backend role `admin` may sign in and inspect data in
  /// Admin-only mode. Client-side restriction; backend RLS remains unchanged.
  bool get isAllowedInAdminOnlyMode => this == AdvisorBackendRole.admin;

  static AdvisorBackendRole fromDb(String value) {
    return AdvisorBackendRole.values.firstWhere(
      (e) => e.dbValue == value.trim().toLowerCase(),
      orElse: () => AdvisorBackendRole.interviewer,
    );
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
