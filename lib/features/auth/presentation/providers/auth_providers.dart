import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_mapper.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/network/supabase_service.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/advisor_profile.dart';
import '../../domain/entities/pa_registration_result.dart';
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

/// Emits `true` when an active authenticated session exists.
final authSessionStreamProvider = StreamProvider<bool>((ref) async* {
  final repo = ref.watch(authRepositoryProvider);
  yield repo.isAuthenticated;
  yield* repo.watchAuthenticatedState();
});

/// Resolves the authenticated Advisight profile from `public.profiles` and
/// role-specific metadata tables.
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

class PaRegistrationState {
  const PaRegistrationState({
    this.isSubmitting = false,
    this.errorMessage,
    this.result,
  });

  final bool isSubmitting;
  final String? errorMessage;
  final PaRegistrationResult? result;

  PaRegistrationState copyWith({
    bool? isSubmitting,
    String? errorMessage,
    PaRegistrationResult? result,
    bool clearError = false,
    bool clearResult = false,
  }) {
    return PaRegistrationState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      result: clearResult ? null : (result ?? this.result),
    );
  }
}

class PaRegistrationController extends Notifier<PaRegistrationState> {
  @override
  PaRegistrationState build() => const PaRegistrationState();

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) async {
    if (state.isSubmitting) return false;
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearResult: true,
    );
    try {
      final result = await ref.read(authRepositoryProvider).registerAdvisor(
            fullName: fullName,
            email: email,
            password: password,
            identityNote: identityNote,
          );
      state = PaRegistrationState(isSubmitting: false, result: result);
      return true;
    } on Failure catch (failure) {
      state = PaRegistrationState(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    } catch (e) {
      state = PaRegistrationState(
        isSubmitting: false,
        errorMessage: ErrorMapper.map(e).message,
      );
      return false;
    }
  }

  void clear() {
    state = const PaRegistrationState();
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }
}

final paRegistrationControllerProvider =
    NotifierProvider<PaRegistrationController, PaRegistrationState>(
      PaRegistrationController.new,
    );

class AdvisorStatusState {
  const AdvisorStatusState({
    this.isBusy = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isBusy;
  final String? errorMessage;
  final String? feedbackMessage;
}

class AdvisorStatusController extends Notifier<AdvisorStatusState> {
  @override
  AdvisorStatusState build() => const AdvisorStatusState();

  Future<void> refreshStatus() async {
    if (state.isBusy) return;
    state = const AdvisorStatusState(isBusy: true);
    try {
      ref.invalidate(currentAdvisorProvider);
      await ref.read(currentAdvisorProvider.future);
      state = const AdvisorStatusState(
        isBusy: false,
        feedbackMessage: 'Status akun terbaru telah diperiksa.',
      );
    } on Failure catch (f) {
      state = AdvisorStatusState(isBusy: false, errorMessage: f.message);
    } catch (e) {
      state = AdvisorStatusState(
        isBusy: false,
        errorMessage: ErrorMapper.map(e).message,
      );
    }
  }

  Future<void> resendVerificationEmail(String email) async {
    if (state.isBusy) return;
    state = const AdvisorStatusState(isBusy: true);
    try {
      await ref.read(authRepositoryProvider).resendVerificationEmail(
            email: email,
          );
      state = AdvisorStatusState(
        isBusy: false,
        feedbackMessage:
            'Tautan verifikasi email telah dikirim ulang ke ${email.trim()}.',
      );
    } on Failure catch (f) {
      state = AdvisorStatusState(isBusy: false, errorMessage: f.message);
    } catch (e) {
      state = AdvisorStatusState(
        isBusy: false,
        errorMessage: ErrorMapper.map(e).message,
      );
    }
  }

  Future<bool> resubmitRegistration({
    required String fullName,
    String? identityNote,
  }) async {
    if (state.isBusy) return false;
    state = const AdvisorStatusState(isBusy: true);
    try {
      await ref.read(authRepositoryProvider).resubmitAdvisorRegistration(
            fullName: fullName,
            identityNote: identityNote,
          );
      ref.invalidate(currentAdvisorProvider);
      await ref.read(currentAdvisorProvider.future);
      state = const AdvisorStatusState(
        isBusy: false,
        feedbackMessage:
            'Pengajuan ulang berhasil dikirim. Akun kembali berstatus menunggu persetujuan Admin.',
      );
      return true;
    } on Failure catch (f) {
      state = AdvisorStatusState(isBusy: false, errorMessage: f.message);
      return false;
    } catch (e) {
      state = AdvisorStatusState(
        isBusy: false,
        errorMessage: ErrorMapper.map(e).message,
      );
      return false;
    }
  }
}

final advisorStatusControllerProvider =
    NotifierProvider<AdvisorStatusController, AdvisorStatusState>(
      AdvisorStatusController.new,
    );
