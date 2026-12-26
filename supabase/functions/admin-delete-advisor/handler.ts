export interface AdminDeleteAdvisorPayload {
  advisor_user_id?: unknown;
  admin_password?: unknown;
}

export interface AdminCaller {
  userId: string;
  email: string;
  role: string;
}

export interface AdminDeleteAdvisorDeps {
  getCaller(authHeader: string): Promise<{ caller: AdminCaller | null; error?: string }>;
  verifyAdminPassword(input: { email: string; password: string }): Promise<boolean>;
  getTargetRole(userId: string): Promise<string | null>;
  deleteAdvisorAssignments(advisorUserId: string): Promise<number>;
  deleteAdvisorConsultations(advisorUserId: string): Promise<void>;
  deleteAdvisorAuthUser(advisorUserId: string): Promise<{ ok: boolean; errorMessage?: string }>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export async function handleAdminDeleteAdvisor(
  authHeader: string | null,
  rawBody: unknown,
  deps: AdminDeleteAdvisorDeps,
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
        error: 'Akses ditolak. Hanya Admin yang dapat menghapus akun Dosen PA.',
      },
    };
  }

  if (!rawBody || typeof rawBody !== 'object') {
    return { status: 400, body: { error: 'Payload JSON tidak valid.' } };
  }

  const payload = rawBody as AdminDeleteAdvisorPayload;
  const targetUserId =
    typeof payload.advisor_user_id === 'string'
      ? payload.advisor_user_id.trim()
      : '';
  const adminPassword =
    typeof payload.admin_password === 'string' ? payload.admin_password : '';

  if (!UUID_REGEX.test(targetUserId)) {
    return {
      status: 400,
      body: { error: 'ID akun Dosen PA tidak valid.' },
    };
  }

  if (targetUserId === caller.userId) {
    return {
      status: 400,
      body: { error: 'Anda tidak dapat menghapus akun Admin yang sedang aktif.' },
    };
  }

  if (adminPassword.trim().length === 0) {
    return {
      status: 400,
      body: { error: 'Kata sandi Admin wajib dimasukkan untuk konfirmasi.' },
    };
  }

  const validPassword = await deps.verifyAdminPassword({
    email: caller.email,
    password: adminPassword,
  });
  if (!validPassword) {
    return {
      status: 401,
      body: { error: 'Kata sandi Admin tidak sesuai.' },
    };
  }

  const targetRole = await deps.getTargetRole(targetUserId);
  if (!targetRole) {
    return {
      status: 404,
      body: { error: 'Akun Dosen PA tidak ditemukan.' },
    };
  }

  if (targetRole !== 'advisor') {
    return {
      status: 403,
      body: { error: 'Hanya akun dengan role Dosen PA yang dapat dihapus lewat menu ini.' },
    };
  }

  const deletedAssignments = await deps.deleteAdvisorAssignments(targetUserId);
  await deps.deleteAdvisorConsultations(targetUserId);

  const delRes = await deps.deleteAdvisorAuthUser(targetUserId);
  if (!delRes.ok) {
    return {
      status: 500,
      body: {
        error:
          delRes.errorMessage ??
          'Gagal menghapus akun Dosen PA dari server autentikasi.',
      },
    };
  }

  return {
    status: 200,
    body: {
      deleted_user_id: targetUserId,
      deleted_assignments_count: deletedAssignments,
      message: 'Akun Dosen PA dan seluruh penugasannya berhasil dihapus.',
    },
  };
}
