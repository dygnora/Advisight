import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/admin_remote_datasource.dart';
import '../../data/repositories/admin_management_repository_impl.dart';
import '../../domain/entities/admin_management_models.dart';
import '../../domain/repositories/admin_management_repository.dart';

final adminRemoteDataSourceProvider = Provider<AdminRemoteDataSource>((ref) {
  return SupabaseAdminRemoteDataSource(ref.watch(supabaseClientProvider));
});

final adminManagementRepositoryProvider = Provider<AdminManagementRepository>((
  ref,
) {
  return AdminManagementRepositoryImpl(
    ref.watch(adminRemoteDataSourceProvider),
  );
});

Future<AdvisorProfile> _requireAdminActor(Ref ref) async {
  final actor = await ref.watch(currentAdvisorProvider.future);
  if (actor == null || !actor.isAdmin) {
    throw const AuthorizationFailure(
      'Halaman manajemen hanya tersedia untuk Admin sistem.',
      'ADMIN_ROLE_REQUIRED',
    );
  }
  return actor;
}

Duration? _noRetry(int retryCount, Object error) => null;

final adminAdvisorsListProvider = FutureProvider<List<AdminAdvisorAccount>>((
  ref,
) async {
  final actor = await _requireAdminActor(ref);
  return ref.read(adminManagementRepositoryProvider).fetchAdvisors(actor: actor);
}, retry: _noRetry);

final adminUnlinkedRespondentsProvider =
    FutureProvider<List<UnlinkedRespondentCandidate>>((ref) async {
      final actor = await _requireAdminActor(ref);
      return ref
          .read(adminManagementRepositoryProvider)
          .fetchUnlinkedRespondents(actor: actor);
    }, retry: _noRetry);

final adminLinkedStudentsProvider =
    FutureProvider<List<LinkedStudentAccount>>((ref) async {
      final actor = await _requireAdminActor(ref);
      return ref
          .read(adminManagementRepositoryProvider)
          .fetchLinkedStudentAccounts(actor: actor);
    }, retry: _noRetry);

final adminAssignmentCandidatesProvider =
    FutureProvider<List<AdminAssignmentCandidate>>((ref) async {
      final actor = await _requireAdminActor(ref);
      return ref
          .read(adminManagementRepositoryProvider)
          .fetchAssignmentCandidates(actor: actor);
    }, retry: _noRetry);

final adminAssignmentHistoryProvider =
    FutureProvider<List<AdvisorAssignmentHistoryItem>>((ref) async {
      final actor = await _requireAdminActor(ref);
      return ref
          .read(adminManagementRepositoryProvider)
          .fetchAssignmentHistory(actor: actor);
    }, retry: _noRetry);
