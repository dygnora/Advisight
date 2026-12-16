import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../domain/policies/student_access_policy.dart';

/// Temporary development/Admin-only testing policy (Option B).
///
/// Allows inspecting all available AkademikQ respondents ONLY for authorized
/// Admin accounts when running in [AppEnvironment.development]. Rejects
/// non-admin roles (e.g. `interviewer`) and refuses execution in production
/// (fail-closed). Note: client-side only; backend RLS remains unchanged.
class DevelopmentAllStudentsPolicy implements StudentAccessPolicy {
  const DevelopmentAllStudentsPolicy(this._environmentConfig);

  final AppEnvironmentConfig _environmentConfig;

  @override
  StudentAccessMode get accessMode => StudentAccessMode.developmentUnscoped;

  @override
  bool get isAdvisorScoped => false;

  @override
  void ensureAuthorized(AdvisorProfile advisor) {
    if (!_environmentConfig.isDevelopment) {
      throw const AuthorizationException(
        'Akses seluruh data mahasiswa dilarang pada mode produksi. '
            'Terapkan AssignedAdvisorPolicy terlebih dahulu.',
        'PRODUCTION_UNSCOPED_FORBIDDEN',
      );
    }
    if (!advisor.isAdmin) {
      throw const AuthorizationException(
        AppConstants.interviewerRoleRejectedMessage,
        AppConstants.interviewerRoleForbiddenCode,
      );
    }
  }

  @override
  Future<StudentAccessEvaluation<T>> apply<T>({
    required AdvisorProfile advisor,
    required List<T> records,
    required String Function(T record) respondentIdSelector,
  }) async {
    ensureAuthorized(advisor);
    return StudentAccessEvaluation<T>(
      records: List<T>.unmodifiable(records),
      accessMode: accessMode,
      isAdvisorScoped: false,
      noticeMessage:
          'Mode Pengembangan (Admin-Only Read-Only): Menampilkan seluruh data '
          'mahasiswa untuk pengujian integrasi. Pembatasan akses per Dosen PA '
          'dan proteksi RLS Admin-only di backend belum diterapkan.',
    );
  }
}

/// Fail-closed production policy used when [AppEnvironment.production] is active
/// before an advisor-student assignment table and RLS are approved in Supabase.
class FailClosedProductionPolicy implements StudentAccessPolicy {
  const FailClosedProductionPolicy();

  @override
  StudentAccessMode get accessMode => StudentAccessMode.productionAdvisorScoped;

  @override
  bool get isAdvisorScoped => false;

  @override
  void ensureAuthorized(AdvisorProfile advisor) {
    throw const AuthorizationException(
      'Akses data mahasiswa dinonaktifkan pada mode produksi karena mekanisme '
          'penugasan Dosen PA (AssignedAdvisorPolicy) dan RLS belum tersedia di database.',
      'ASSIGNED_ADVISOR_POLICY_MISSING',
    );
  }

  @override
  Future<StudentAccessEvaluation<T>> apply<T>({
    required AdvisorProfile advisor,
    required List<T> records,
    required String Function(T record) respondentIdSelector,
  }) async {
    ensureAuthorized(advisor);
    return const StudentAccessEvaluation(
      records: [],
      accessMode: StudentAccessMode.productionAdvisorScoped,
      isAdvisorScoped: false,
      noticeMessage: 'Akses diblokir (fail-closed).',
    );
  }
}

final studentAccessPolicyProvider = Provider<StudentAccessPolicy>((ref) {
  final envConfig = ref.watch(appEnvironmentConfigProvider);
  if (envConfig.isDevelopment) {
    return DevelopmentAllStudentsPolicy(envConfig);
  }
  return const FailClosedProductionPolicy();
});
