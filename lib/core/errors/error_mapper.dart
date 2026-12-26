import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_exception.dart';
import 'failure.dart';

/// Translates infrastructure exceptions into clear, non-technical Indonesian
/// [Failure] objects for Presentation Layer consumption.
class ErrorMapper {
  const ErrorMapper._();

  static Failure map(Object error) {
    if (error is Failure) return error;

    if (error is ConfigurationException) {
      return ConfigurationFailure(error.message, error.code);
    }
    if (error is AuthenticationException) {
      return AuthenticationFailure(error.message, error.code);
    }
    if (error is AuthorizationException) {
      return AuthorizationFailure(error.message, error.code);
    }
    if (error is NetworkException) {
      return NetworkFailure(error.message, error.code);
    }
    if (error is ServerException) {
      return ServerFailure(error.message, error.code);
    }
    if (error is ValidationException) {
      return ValidationFailure(error.message, error.code);
    }

    if (error is AuthException) {
      return AuthenticationFailure(_mapSupabaseAuthMessage(error.message));
    }

    if (error is PostgrestException) {
      return ServerFailure(
        'Gagal mengakses data server. Silakan coba beberapa saat lagi.',
        error.code,
      );
    }

    if (error is SocketException) {
      return const NetworkFailure(
        'Tidak dapat terhubung ke jaringan. Periksa koneksi internet Anda.',
        'NO_INTERNET',
      );
    }

    return const UnknownFailure(
      'Terjadi kendala teknis yang tidak terduga. Silakan coba lagi.',
    );
  }

  static String _mapSupabaseAuthMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Identitas atau kata sandi tidak valid.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email akun Dosen PA belum dikonfirmasi.';
    }
    if (lower.contains('too many requests') || lower.contains('rate limit')) {
      return 'Terlalu banyak percobaan masuk. Tunggu beberapa saat lalu coba lagi.';
    }
    if (lower.contains('network') || lower.contains('socket')) {
      return 'Gagal terhubung ke server autentikasi. Periksa koneksi internet Anda.';
    }
    return 'Autentikasi gagal: $raw';
  }
}
