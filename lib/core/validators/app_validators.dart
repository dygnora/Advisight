/// Reusable input validators for Advisight forms.
class AppValidators {
  const AppValidators._();

  static String? loginIdentifier(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email atau NIM wajib diisi';
    }
    if (trimmed.contains('@')) {
      final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
      if (!emailRegex.hasMatch(trimmed)) {
        return 'Format email tidak valid';
      }
      return null;
    }
    if (!RegExp(r'^[A-Za-z0-9._-]{4,32}$').hasMatch(trimmed)) {
      return 'Masukkan email yang valid atau NIM (4–32 karakter)';
    }
    return null;
  }

  static String? unifiedLoginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < 4) {
      return 'Kata sandi minimal 4 karakter';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi';
    }
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Format email tidak valid';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < 6) {
      return 'Kata sandi minimal 6 karakter';
    }
    return null;
  }

  static String? studentNim(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'NIM wajib diisi';
    }
    if (!RegExp(r'^[A-Za-z0-9._-]{4,32}$').hasMatch(trimmed)) {
      return 'Format NIM tidak valid (4–32 karakter alfanumerik)';
    }
    return null;
  }

  static String? studentLoginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < 4) {
      return 'Kata sandi minimal 4 karakter';
    }
    return null;
  }

  static String? newStudentPassword(String? value, {String? nim}) {
    final baseError = registrationPassword(value);
    if (baseError != null) return baseError;
    if (nim != null &&
        nim.trim().isNotEmpty &&
        value!.trim() == nim.trim()) {
      return 'Kata sandi baru tidak boleh sama dengan NIM Anda';
    }
    return null;
  }

  static String? fullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nama lengkap wajib diisi';
    }
    if (trimmed.length < 3) {
      return 'Nama lengkap minimal 3 karakter';
    }
    return null;
  }

  static String? nidn(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'NIDN wajib diisi';
    }
    if (trimmed.length < 4) {
      return 'NIDN minimal 4 karakter';
    }
    if (trimmed.length > 30) {
      return 'NIDN maksimal 30 karakter';
    }
    return null;
  }

  static String? registrationPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < 8) {
      return 'Kata sandi minimal 8 karakter';
    }
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(value);
    final hasDigit = RegExp(r'[0-9]').hasMatch(value);
    if (!hasLetter || !hasDigit) {
      return 'Kata sandi harus mengandung huruf dan angka';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Konfirmasi kata sandi wajib diisi';
    }
    if (value != original) {
      return 'Konfirmasi kata sandi tidak sama';
    }
    return null;
  }
}
