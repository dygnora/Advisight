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

  /// Unified entry point accepting either Email (Admin / Dosen PA) or NIM
  /// string (Mahasiswa). Role authorization is strictly resolved on backend.
  Future<bool> signInWithIdentifier({
    required String identifier,
    required String password,
  }) async {
    final trimmed = identifier.trim();
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (trimmed.contains('@')) {
        await ref
            .read(signInAdvisorUseCaseProvider)
            .call(email: trimmed, password: password);
      } else {
        await ref
            .read(authRepositoryProvider)
            .signInStudentWithNim(nim: trimmed, password: password);
      }
      state = state.copyWith(isLoading: false);
      return true;
    } on Failure catch (failure) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _normalizeLoginFailureMessage(failure),
      );
      return false;
    } catch (e) {
      final mapped = ErrorMapper.map(e);
      state = state.copyWith(
        isLoading: false,
        errorMessage: _normalizeLoginFailureMessage(mapped),
      );
      return false;
    }
  }

  String _normalizeLoginFailureMessage(Failure failure) {
    if (failure is AuthenticationFailure) {
      final code = failure.code ?? '';
      final lower = failure.message.toLowerCase();
      final isCredentialMismatch =
          code == 'INVALID_NIM_CREDENTIALS' ||
          lower.contains('invalid login credentials') ||
          lower.contains('email atau kata sandi') ||
          lower.contains('nim atau kata sandi') ||
          lower.contains('kata sandi tidak sesuai') ||
          lower.contains('kata sandi salah');
      if (isCredentialMismatch) {
        return 'Identitas atau kata sandi tidak valid.';
      }
    }
    return failure.message;
  }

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

  Future<bool> signInStudentWithNim({
    required String nim,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await ref
          .read(authRepositoryProvider)
          .signInStudentWithNim(nim: nim, password: password);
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

class StudentPasswordState {
  const StudentPasswordState({
    this.isSubmitting = false,
    this.errorMessage,
    this.successMessage,
  });

  final bool isSubmitting;
  final String? errorMessage;
  final String? successMessage;
}

class StudentPasswordController extends Notifier<StudentPasswordState> {
  @override
  StudentPasswordState build() => const StudentPasswordState();

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (state.isSubmitting) return false;
    state = const StudentPasswordState(isSubmitting: true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changeStudentPassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      // Segarkan profil dari backend agar status initialPasswordChangeRecommended
      // benar-benar berasal dari database, bukan state client semata.
      ref.invalidate(currentAdvisorProvider);
      await ref.read(currentAdvisorProvider.future);
      state = const StudentPasswordState(
        isSubmitting: false,
        successMessage:
            'Kata sandi berhasil diperbarui. Pengingat password awal telah dinonaktifkan.',
      );
      return true;
    } on Failure catch (f) {
      state = StudentPasswordState(isSubmitting: false, errorMessage: f.message);
      return false;
    } catch (e) {
      state = StudentPasswordState(
        isSubmitting: false,
        errorMessage: ErrorMapper.map(e).message,
      );
      return false;
    }
  }

  void clearMessages() {
    if (state.errorMessage != null || state.successMessage != null) {
      state = const StudentPasswordState();
    }
  }
}

final studentPasswordControllerProvider =
    NotifierProvider<StudentPasswordController, StudentPasswordState>(
      StudentPasswordController.new,
    );

class ProfileEditState {
  const ProfileEditState({
    this.isSaving = false,
    this.errorMessage,
  });

  final bool isSaving;
  final String? errorMessage;
}

class ProfileEditController extends Notifier<ProfileEditState> {
  @override
  ProfileEditState build() => const ProfileEditState();

  Future<bool> updateFullName(String fullName) async {
    if (state.isSaving) return false;
    state = const ProfileEditState(isSaving: true);
    try {
      await ref
          .read(authRepositoryProvider)
          .updateProfileFullName(fullName: fullName);
      ref.invalidate(currentAdvisorProvider);
      await ref.read(currentAdvisorProvider.future);
      state = const ProfileEditState(isSaving: false);
      return true;
    } on Failure catch (f) {
      state = ProfileEditState(isSaving: false, errorMessage: f.message);
      return false;
    } catch (e) {
      state = ProfileEditState(
        isSaving: false,
        errorMessage: ErrorMapper.map(e).message,
      );
      return false;
    }
  }
}

final profileEditControllerProvider =
    NotifierProvider<ProfileEditController, ProfileEditState>(
      ProfileEditController.new,
    );
