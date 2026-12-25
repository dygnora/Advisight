export interface StudentProvisionPayload {
  respondent_id?: unknown;
  email?: unknown;
}

export interface ProvisioningRespondent {
  id: string;
  full_name: string;
  nim: string;
}

export interface ProvisioningEnv {
  smtpEnabled: boolean;
  allowReturnSetupLink: boolean;
  redirectTo?: string;
}

export interface ProvisioningDeps {
  getCallerUserId(authHeader: string): Promise<{ userId: string | null; error?: string }>;
  isAdminUser(userId: string): Promise<boolean>;
  findRespondentById(respondentId: string): Promise<ProvisioningRespondent | null>;
  isRespondentLinked(respondentId: string): Promise<boolean>;
  createStudentAuthUser(input: {
    email: string;
    fullName: string;
  }): Promise<{ userId?: string; errorMessage?: string; isDuplicateEmail?: boolean }>;
  ensureStudentProfileAndLink(input: {
    userId: string;
    fullName: string;
    respondentId: string;
    linkedBy: string;
  }): Promise<{ ok: boolean; errorMessage?: string; isConflict?: boolean }>;
  deleteAuthUser(userId: string): Promise<void>;
  sendInviteEmail(input: {
    email: string;
    fullName: string;
    redirectTo?: string;
  }): Promise<{ sent: boolean; errorMessage?: string }>;
  generateInviteLink(input: {
    email: string;
    redirectTo?: string;
  }): Promise<{ actionLink?: string; errorMessage?: string }>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export async function handleCreateStudentAccount(
  authHeader: string | null,
  rawBody: unknown,
  deps: ProvisioningDeps,
  env: ProvisioningEnv,
): Promise<HandlerHttpResponse> {
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return {
      status: 401,
      body: { error: 'Token autentikasi Admin diperlukan.' },
    };
  }

  const caller = await deps.getCallerUserId(authHeader);
  if (!caller.userId) {
    return {
      status: 401,
      body: { error: caller.error ?? 'Sesi tidak valid atau telah berakhir.' },
    };
  }

  const isAdmin = await deps.isAdminUser(caller.userId);
  if (!isAdmin) {
    return {
      status: 403,
      body: { error: 'Akses ditolak. Hanya Admin yang dapat membuat akun mahasiswa.' },
    };
  }

  if (!rawBody || typeof rawBody !== 'object') {
    return {
      status: 400,
      body: { error: 'Payload JSON tidak valid.' },
    };
  }

  const payload = rawBody as StudentProvisionPayload;
  const respondentId =
    typeof payload.respondent_id === 'string' ? payload.respondent_id.trim() : '';
  const email =
    typeof payload.email === 'string' ? payload.email.trim().toLowerCase() : '';

  if (!UUID_REGEX.test(respondentId)) {
    return {
      status: 400,
      body: { error: 'respondent_id harus berupa UUID responden AkademikQ yang valid.' },
    };
  }

  if (!EMAIL_REGEX.test(email)) {
    return {
      status: 400,
      body: { error: 'Format email mahasiswa tidak valid.' },
    };
  }

  const respondent = await deps.findRespondentById(respondentId);
  if (!respondent) {
    return {
      status: 404,
      body: {
        error:
          'Data responden AkademikQ tidak ditemukan. Akun mahasiswa hanya boleh dibuat untuk responden yang sudah terdaftar.',
      },
    };
  }

  const alreadyLinked = await deps.isRespondentLinked(respondent.id);
  if (alreadyLinked) {
    return {
      status: 409,
      body: {
        error: 'Responden ini sudah terhubung 1:1 ke akun mahasiswa Advisight lain.',
      },
    };
  }

  // Buat Auth user dengan app_metadata.provisioned_role = 'student' (tanpa
  // password tetap dari Admin) agar handle_new_user() membuat profil student.
  const createdAuth = await deps.createStudentAuthUser({
    email,
    fullName: respondent.full_name,
  });

  if (!createdAuth.userId) {
    return {
      status: createdAuth.isDuplicateEmail ? 409 : 400,
      body: {
        error: createdAuth.isDuplicateEmail
          ? 'Email ini sudah terdaftar pada akun lain.'
          : (createdAuth.errorMessage ?? 'Gagal membuat akun autentikasi mahasiswa.'),
      },
    };
  }

  const newUserId = createdAuth.userId;

  // Kaitkan 1:1 pada public.student_accounts; jika gagal, jalankan kompensasi
  // menghapus Auth user agar tidak meninggalkan akun yatim.
  const linkResult = await deps.ensureStudentProfileAndLink({
    userId: newUserId,
    fullName: respondent.full_name,
    respondentId: respondent.id,
    linkedBy: caller.userId,
  });

  if (!linkResult.ok) {
    try {
      await deps.deleteAuthUser(newUserId);
    } catch {
      // Penanganan error terisolasi agar tetap mengembalikan status kegagalan transaksi.
    }

    return {
      status: linkResult.isConflict ? 409 : 500,
      body: {
        error:
          linkResult.errorMessage ??
          'Gagal mengaitkan akun mahasiswa dengan data responden. Pembuatan akun dibatalkan.',
      },
    };
  }

  let setupLink: string | null = null;
  let message: string;

  if (env.smtpEnabled) {
    const inviteRes = await deps.sendInviteEmail({
      email,
      fullName: respondent.full_name,
      redirectTo: env.redirectTo,
    });
    if (inviteRes.sent) {
      message =
        `Akun mahasiswa untuk ${respondent.full_name} (NIM ${respondent.nim}) berhasil dibuat, ` +
        `terhubung 1:1, dan email undangan pengaturan kata sandi telah dikirim ke ${email}.`;
    } else {
      message =
        `Akun mahasiswa untuk ${respondent.full_name} (NIM ${respondent.nim}) berhasil dibuat dan terhubung 1:1, ` +
        `namun pengiriman email undangan melalui SMTP belum berhasil (${inviteRes.errorMessage ?? 'periksa konfigurasi SMTP Supabase'}).`;
    }
  } else {
    if (env.allowReturnSetupLink) {
      const linkGen = await deps.generateInviteLink({
        email,
        redirectTo: env.redirectTo,
      });
      setupLink = linkGen.actionLink ?? null;
    }
    message = setupLink
      ? `Akun mahasiswa untuk ${respondent.full_name} (NIM ${respondent.nim}) berhasil dibuat dan terhubung 1:1. ` +
        'Konfigurasi SMTP belum aktif; tautan aktivasi sekali pakai disiapkan untuk penyerahan aman ke mahasiswa.'
      : `Akun mahasiswa untuk ${respondent.full_name} (NIM ${respondent.nim}) berhasil dibuat dan terhubung 1:1. ` +
        'Email undangan belum dikirim karena SMTP Supabase Auth belum dikonfigurasi.';
  }

  return {
    status: 201,
    body: {
      user_id: newUserId,
      respondent_id: respondent.id,
      email,
      message,
      ...(setupLink ? { setup_link: setupLink } : {}),
    },
  };
}
