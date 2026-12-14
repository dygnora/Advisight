import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_mapper.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/network/supabase_service.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/advisor_profile.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/get_current_advisor_usecase.dart';
import '../../domain/usecases/sign_in_advisor_usecase.dart';
import '../../domain/usecases/sign_out_advisor_usecase.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  return SupabaseAuthRemoteDataSource(ref.watch(supabaseClientProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(ref.watch(authRemoteDataSourceProvider));
});

final signInAdvisorUseCaseProvider = Provider<SignInAdvisorUseCase>((ref) {
  return SignInAdvisorUseCase(ref.watch(authRepositoryProvider));
});

final signOutAdvisorUseCaseProvider = Provider<SignOutAdvisorUseCase>((ref) {
  return SignOutAdvisorUseCase(ref.watch(authRepositoryProvider));
});

final getCurrentAdvisorUseCaseProvider = Provider<GetCurrentAdvisorUseCase>((
  ref,
) {
  return GetCurrentAdvisorUseCase(ref.watch(authRepositoryProvider));
});

Duration? _noRetry(int retryCount, Object error) => null;

/// Emits `true` when an active authenticated PA session exists.
final authSessionStreamProvider = StreamProvider<bool>((ref) async* {
  final repo = ref.watch(authRepositoryProvider);
  yield repo.isAuthenticated;
  yield* repo.watchAuthenticatedState();
});

/// Resolves the authenticated Dosen PA profile from `public.profiles`.
final currentAdvisorProvider = FutureProvider<AdvisorProfile?>((ref) async {
  final isSignedIn = ref.watch(authSessionStreamProvider).value ?? false;
  if (!isSignedIn) return null;
  return ref.read(getCurrentAdvisorUseCaseProvider).call();
}, retry: _noRetry);

class LoginState {
  const LoginState({this.isLoading = false, this.errorMessage});

  final bool isLoading;
  final String? errorMessage;

  LoginState copyWith({bool? isLoading, String? errorMessage}) {
    return LoginState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  Future<bool> signIn({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await ref
          .read(signInAdvisorUseCaseProvider)
          .call(email: email, password: password);
      state = state.copyWith(isLoading: false);
      return true;
    } on Failure catch (failure) {
      state = state.copyWith(isLoading: false, errorMessage: failure.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ErrorMapper.map(e).message,
      );
      return false;
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }
}

final loginControllerProvider = NotifierProvider<LoginController, LoginState>(
  LoginController.new,
);
