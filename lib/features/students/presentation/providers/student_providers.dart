import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/student_academic_remote_datasource.dart';
import '../../data/policies/student_access_policy_impl.dart';
import '../../data/repositories/student_academic_repository_impl.dart';
import '../../domain/entities/instrument_reference.dart';
import '../../domain/entities/student_academic_profile.dart';
import '../../domain/policies/student_access_policy.dart';
import '../../domain/repositories/student_academic_repository.dart';
import '../../domain/usecases/get_students_academic_profiles_usecase.dart';
import '../../domain/usecases/validate_academic_readiness_usecase.dart';

final studentAcademicRemoteDataSourceProvider =
    Provider<StudentAcademicRemoteDataSource>((ref) {
      return SupabaseStudentAcademicRemoteDataSource(
        ref.watch(supabaseClientProvider),
      );
    });

final validateAcademicReadinessUseCaseProvider =
    Provider<ValidateAcademicReadinessUseCase>((ref) {
      return const ValidateAcademicReadinessUseCase();
    });

final studentAcademicRepositoryProvider = Provider<StudentAcademicRepository>((
  ref,
) {
  return StudentAcademicRepositoryImpl(
    remoteDataSource: ref.watch(studentAcademicRemoteDataSourceProvider),
    accessPolicy: ref.watch(studentAccessPolicyProvider),
    readinessValidator: ref.watch(validateAcademicReadinessUseCaseProvider),
  );
});

final getStudentsAcademicProfilesUseCaseProvider =
    Provider<GetStudentsAcademicProfilesUseCase>((ref) {
      return GetStudentsAcademicProfilesUseCase(
        ref.watch(studentAcademicRepositoryProvider),
      );
    });

Duration? _noRetry(int retryCount, Object error) => null;

final studentAcademicProfilesProvider =
    FutureProvider<StudentAccessEvaluation<StudentAcademicProfile>>((
      ref,
    ) async {
      final advisor = await ref.watch(currentAdvisorProvider.future);
      if (advisor == null) {
        throw const AuthenticationFailure(
          'Sesi Dosen PA tidak aktif atau profil tidak ditemukan.',
        );
      }
      return ref
          .read(getStudentsAcademicProfilesUseCaseProvider)
          .call(advisor: advisor);
    }, retry: _noRetry);

final activeInstrumentReferenceProvider = FutureProvider<InstrumentReference?>((
  ref,
) async {
  return ref
      .read(studentAcademicRepositoryProvider)
      .fetchActiveInstrumentReference();
}, retry: _noRetry);
