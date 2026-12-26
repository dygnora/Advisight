export interface AdminResetPasswordPayload {
  target_user_id?: unknown;
  new_password?: unknown;
}

export interface AdminCaller {
  userId: string;
  role: string;
}

export interface TargetAccountInfo {
  userId: string;
  role: string;
  loginNim?: string;
}

export interface AdminResetPasswordDeps {
  getCaller(authHeader: string): Promise<{ caller: AdminCaller | null; error?: string }>;
  getTargetAccount(userId: string): Promise<TargetAccountInfo | null>;
  updateAuthUserPassword(input: {
    userId: string;
    newPassword: string;
  }): Promise<{ ok: boolean; errorMessage?: string }>;
  syncStudentPasswordStatus(input: {
    userId: string;
    isBackToInitialNim: boolean;
  }): Promise<void>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export async function handleAdminResetUserPassword(
  authHeader: string | null,
  rawBody: unknown,
  deps: AdminResetPasswordDeps,
): Promise<HandlerHttpResponse> {
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return {
      status: 401,
      body: { error: 'Token autentikasi Admin diperlukan.' },
    };
  }

  const { caller, error } = await deps.getCaller(authHeader);
  if (!caller) {
    return {
      status: 401,
      body: { error: error ?? 'Sesi tidak valid atau telah berakhir.' },
    };
  }

  if (caller.role !== 'admin') {
    return {
      status: 403,
      body: {
        error:
          'Akses ditolak. Hanya Admin yang dapat mengubah kata sandi akun PA atau Mahasiswa.',
      },
    };
  }

  if (!rawBody || typeof rawBody !== 'object') {
    return { status: 400, body: { error: 'Payload JSON tidak valid.' } };
  }

  const payload = rawBody as AdminResetPasswordPayload;
  const targetUserId =
    typeof payload.target_user_id === 'string'
      ? payload.target_user_id.trim()
      : '';
  const newPassword =
    typeof payload.new_password === 'string' ? payload.new_password : '';

  if (!UUID_REGEX.test(targetUserId)) {
    return {
      status: 400,
      body: { error: 'ID akun pengguna tidak valid.' },
    };
  }

  if (targetUserId === caller.userId) {
    return {
      status: 400,
      body: { error: 'Gunakan menu pengaturan akun sendiri untuk akun Admin.' },
    };
  }

  if (
    newPassword.length < 8 ||
    !/[A-Za-z]/.test(newPassword) ||
    !/[0-9]/.test(newPassword)
  ) {
    return {
      status: 400,
      body: {
        error:
          'Kata sandi baru minimal 8 karakter dan mengandung kombinasi huruf serta angka.',
      },
    };
  }

  const target = await deps.getTargetAccount(targetUserId);
  if (!target) {
    return {
      status: 404,
      body: { error: 'Akun pengguna tidak ditemukan.' },
    };
  }

  if (target.role !== 'advisor' && target.role !== 'student') {
    return {
      status: 403,
      body: {
        error:
          'Admin hanya dapat mengubah kata sandi akun Dosen PA atau Mahasiswa melalui menu ini.',
      },
    };
  }

  const updated = await deps.updateAuthUserPassword({
    userId: target.userId,
    newPassword,
  });

  if (!updated.ok) {
    return {
      status: 500,
      body: {
        error:
          updated.errorMessage ??
          'Gagal memperbarui kata sandi pada server autentikasi.',
      },
    };
  }

  if (target.role === 'student') {
    const isBackToNim =
      typeof target.loginNim === 'string' &&
      target.loginNim.trim().length > 0 &&
      newPassword.trim() === target.loginNim.trim();
    await deps.syncStudentPasswordStatus({
      userId: target.userId,
      isBackToInitialNim: isBackToNim,
    });
  }

  return {
    status: 200,
    body: {
      target_user_id: target.userId,
      target_role: target.role,
      message:
        target.role === 'advisor'
          ? 'Kata sandi Dosen PA berhasil diperbarui.'
          : 'Kata sandi Mahasiswa berhasil diperbarui.',
    },
  };
}
