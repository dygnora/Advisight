import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../domain/policies/student_access_policy.dart';

/// Role-based fail-closed policy enforcing Advisight's three official roles:
/// - `admin`: full student dataset access (subject to backend RLS).
/// - `advisor`: approved & email-verified PA scoped strictly to active
///   assigned `respondent_id`s.
/// - `student`: active linked student scoped strictly 1:1 to own
///   `linkedRespondentId`.
///
/// Any unverified, pending, rejected, suspended, unlinked, or unsupported
/// account is denied before reading or returning student data, in both
/// development and production environments.
class RoleBasedStudentAccessPolicy implements StudentAccessPolicy {
  const RoleBasedStudentAccessPolicy(this._environmentConfig);

  final AppEnvironmentConfig _environmentConfig;

  @override
  StudentAccessMode get accessMode => StudentAccessMode.adminFull;

  @override
  bool get isAdvisorScoped => true;

  @override
  void ensureAuthorized(AdvisorProfile advisor) {
    if (advisor.isUnsupportedRole) {
      throw const AuthorizationException(
        AppConstants.unsupportedRoleRejectedMessage,
        AppConstants.unsupportedRoleForbiddenCode,
      );
    }

    if (advisor.isAdmin) {
      return;
    }

    if (advisor.isAdvisor) {
      if (!advisor.isEmailVerified) {
        throw const AuthorizationException(
          'Email akun Dosen PA belum diverifikasi.',
          AppConstants.advisorEmailUnverifiedCode,
        );
      }
      if (advisor.isPendingAdvisor) {
        throw const AuthorizationException(
          'Akun Dosen PA masih menunggu persetujuan Admin.',
          AppConstants.advisorPendingApprovalCode,
        );
      }
      if (advisor.isRejectedAdvisor) {
        throw const AuthorizationException(
          'Registrasi akun Dosen PA Anda ditolak oleh Admin.',
          AppConstants.advisorRejectedCode,
        );
      }
      if (advisor.isSuspendedAdvisor) {
        throw const AuthorizationException(
          'Akun Dosen PA Anda sedang dinonaktifkan sementara oleh Admin.',
          AppConstants.advisorSuspendedCode,
        );
      }
      if (!advisor.isApprovedAdvisor) {
        throw const AuthorizationException(
          'Status persetujuan akun Dosen PA belum aktif.',
          AppConstants.advisorPendingApprovalCode,
        );
      }
      return;
    }

    if (advisor.isStudent) {
      if (!advisor.isActiveLinkedStudent) {
        throw const AuthorizationException(
          'Akun mahasiswa belum terhubung dengan data responden yang valid atau sedang nonaktif.',
          AppConstants.studentUnlinkedCode,
        );
      }
      return;
    }

    throw const AuthorizationException(
      AppConstants.unsupportedRoleRejectedMessage,
      AppConstants.unsupportedRoleForbiddenCode,
    );
  }

  @override
  Future<StudentAccessEvaluation<T>> apply<T>({
    required AdvisorProfile advisor,
    required List<T> records,
    required String Function(T record) respondentIdSelector,
  }) async {
    ensureAuthorized(advisor);

    if (advisor.isAdmin) {
      return StudentAccessEvaluation<T>(
        records: List<T>.unmodifiable(records),
        accessMode: StudentAccessMode.adminFull,
        isAdvisorScoped: false,
        noticeMessage: _environmentConfig.isDevelopment
            ? 'Akses Admin (Mode Pengembangan): Menampilkan seluruh data mahasiswa.'
            : 'Akses Admin: Menampilkan seluruh data mahasiswa sesuai otorisasi sistem.',
      );
    }

    if (advisor.isApprovedAdvisor) {
      final assignedIds = advisor.assignedRespondentIds ?? const <String>{};
      final filtered = records
          .where((record) => assignedIds.contains(respondentIdSelector(record)))
          .toList(growable: false);
      return StudentAccessEvaluation<T>(
        records: List<T>.unmodifiable(filtered),
        accessMode: StudentAccessMode.advisorAssigned,
        isAdvisorScoped: true,
        noticeMessage:
            'Akses Dosen PA: Hanya menampilkan mahasiswa bimbingan yang ditugaskan aktif.',
      );
    }

    final ownRespondentId = advisor.linkedRespondentId;
    final filteredSelf = records
        .where((record) => respondentIdSelector(record) == ownRespondentId)
        .toList(growable: false);
    return StudentAccessEvaluation<T>(
      records: List<T>.unmodifiable(filteredSelf),
      accessMode: StudentAccessMode.studentSelf,
      isAdvisorScoped: true,
      noticeMessage:
          'Akses Mahasiswa: Hanya menampilkan data akademik dan hasil analisis pribadi.',
    );
  }
}

final studentAccessPolicyProvider = Provider<StudentAccessPolicy>((ref) {
  final envConfig = ref.watch(appEnvironmentConfigProvider);
  return RoleBasedStudentAccessPolicy(envConfig);
});
