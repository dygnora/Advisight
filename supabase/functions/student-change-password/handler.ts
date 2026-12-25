export interface StudentChangePasswordPayload {
  current_password?: unknown;
  new_password?: unknown;
}

export interface StudentSecurityAccount {
  userId: string;
  role: string;
  isActive: boolean;
  loginNim: string;
  internalEmail: string;
}

export interface ChangePasswordDeps {
  getCallerUserId(authHeader: string): Promise<{ userId: string | null; error?: string }>;
  getStudentSecurityAccount(userId: string): Promise<StudentSecurityAccount | null>;
  verifyCurrentPassword(input: {
    internalEmail: string;
    currentPassword: string;
  }): Promise<boolean>;
  updateAuthPassword(input: {
    userId: string;
    newPassword: string;
  }): Promise<{ ok: boolean; errorMessage?: string }>;
  markInitialPasswordChanged(userId: string): Promise<{ ok: boolean; changedAt?: string; errorMessage?: string }>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

export async function handleStudentChangePassword(
  authHeader: string | null,
  rawBody: unknown,
  deps: ChangePasswordDeps,
): Promise<HandlerHttpResponse> {
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return { status: 401, body: { error: 'Sesi login mahasiswa diperlukan.' } };
  }

  const caller = await deps.getCallerUserId(authHeader);
  if (!caller.userId) {
    return { status: 401, body: { error: caller.error ?? 'Sesi tidak valid.' } };
  }

  const account = await deps.getStudentSecurityAccount(caller.userId);
  if (!account || account.role !== 'student' || !account.isActive) {
    return {
      status: 403,
      body: { error: 'Hanya akun mahasiswa aktif yang dapat mengubah kata sandi melalui menu ini.' },
    };
  }

  if (!rawBody || typeof rawBody !== 'object') {
    return { status: 400, body: { error: 'Payload tidak valid.' } };
  }

  const payload = rawBody as StudentChangePasswordPayload;
  const currentPassword =
    typeof payload.current_password === 'string' ? payload.current_password : '';
  const newPassword =
    typeof payload.new_password === 'string' ? payload.new_password : '';

  if (currentPassword.length === 0 || newPassword.length === 0) {
    return {
      status: 400,
      body: { error: 'Kata sandi saat ini dan kata sandi baru wajib diisi.' },
    };
  }

  if (newPassword.length < 8 || !/[A-Za-z]/.test(newPassword) || !/[0-9]/.test(newPassword)) {
    return {
      status: 400,
      body: { error: 'Kata sandi baru minimal 8 karakter dan wajib mengandung huruf serta angka.' },
    };
  }

  if (newPassword.trim() === account.loginNim.trim()) {
    return {
      status: 400,
      body: { error: 'Kata sandi baru tidak boleh sama dengan NIM Anda.' },
    };
  }

  if (newPassword === currentPassword) {
    return {
      status: 400,
      body: { error: 'Kata sandi baru harus berbeda dari kata sandi saat ini.' },
    };
  }

  const currentValid = await deps.verifyCurrentPassword({
    internalEmail: account.internalEmail,
    currentPassword,
  });
  if (!currentValid) {
    return {
      status: 401,
      body: { error: 'Kata sandi saat ini tidak sesuai.' },
    };
  }

  const authUpdate = await deps.updateAuthPassword({
    userId: account.userId,
    newPassword,
  });
  if (!authUpdate.ok) {
    return {
      status: 500,
      body: {
        error:
          authUpdate.errorMessage ??
          'Gagal memperbarui kata sandi pada server autentikasi. Status belum diubah.',
      },
    };
  }

  // Dua layanan terpisah (GoTrue Auth dan PostgreSQL DB) tidak berada dalam satu
  // transaksi SQL atomik. Jika pembaruan status DB gagal setelah password GoTrue berubah,
  // lakukan retry singkat lalu compensating rollback ke currentPassword agar konsisten.
  let statusUpdate = await deps.markInitialPasswordChanged(account.userId);
  if (!statusUpdate.ok) {
    statusUpdate = await deps.markInitialPasswordChanged(account.userId);
  }

  if (!statusUpdate.ok) {
    const rollback = await deps.updateAuthPassword({
      userId: account.userId,
      newPassword: currentPassword,
    });
    if (rollback.ok) {
      return {
        status: 503,
        body: {
          error:
            'Pembaruan status database gagal sehingga perubahan kata sandi dibatalkan otomatis. Gunakan kata sandi sebelumnya dan coba lagi.',
          recovery_status: 'ROLLED_BACK_TO_CURRENT_PASSWORD',
          initial_password_change_recommended: true,
        },
      };
    }

    return {
      status: 500,
      body: {
        error:
          statusUpdate.errorMessage ??
          'Kata sandi autentikasi diperbarui, namun pembaruan status dan pemulihan otomatis gagal. Silakan login ulang dengan kata sandi baru untuk rekonsiliasi.',
        recovery_status: 'PARTIAL_AUTH_ONLY_RECONCILIATION_PENDING',
        reconciliation_required: true,
      },
    };
  }

  return {
    status: 200,
    body: {
      success: true,
      initial_password_change_recommended: false,
      password_changed_at: statusUpdate.changedAt ?? new Date().toISOString(),
      message: 'Kata sandi berhasil diperbarui. Gunakan kata sandi baru saat login berikutnya.',
    },
  };
}
