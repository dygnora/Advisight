export interface RegisterAdvisorPayload {
  full_name?: unknown;
  email?: unknown;
  password?: unknown;
  nidn?: unknown;
  identity_note?: unknown;
}

export interface RateLimitResult {
  isLocked: boolean;
}

export interface RegisterAdvisorDeps {
  checkRateLimit(attemptKey: string): Promise<RateLimitResult>;
  recordAttempt(attemptKey: string): Promise<RateLimitResult>;
  createPendingAdvisorUser(input: {
    email: string;
    password: string;
    fullName: string;
    nidn: string;
  }): Promise<{
    userId?: string;
    isDuplicate?: boolean;
    errorMessage?: string;
  }>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

const EMAIL_REGEX = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

export async function handleRegisterAdvisor(
  rawBody: unknown,
  clientIpKey: string,
  deps: RegisterAdvisorDeps,
): Promise<HandlerHttpResponse> {
  if (!rawBody || typeof rawBody !== 'object') {
    return { status: 400, body: { error: 'Data pendaftaran tidak valid.' } };
  }

  const ipBucket = `reg_adv_ip:${clientIpKey}`;
  const rateState = await deps.checkRateLimit(ipBucket);
  if (rateState.isLocked) {
    return {
      status: 429,
      body: {
        error:
          'Terlalu banyak percobaan pendaftaran dari perangkat ini. Silakan tunggu beberapa menit lalu coba lagi.',
      },
    };
  }

  const payload = rawBody as RegisterAdvisorPayload;
  const fullName =
    typeof payload.full_name === 'string' ? payload.full_name.trim() : '';
  const email =
    typeof payload.email === 'string' ? payload.email.trim().toLowerCase() : '';
  const password =
    typeof payload.password === 'string' ? payload.password : '';
  const rawNidn =
    typeof payload.nidn === 'string'
      ? payload.nidn
      : (typeof payload.identity_note === 'string' ? payload.identity_note : '');
  const nidn = rawNidn.trim();

  if (fullName.length < 3 || fullName.length > 120) {
    return {
      status: 400,
      body: { error: 'Nama lengkap wajib diisi (3–120 karakter).' },
    };
  }

  if (!EMAIL_REGEX.test(email)) {
    return {
      status: 400,
      body: { error: 'Format email tidak valid.' },
    };
  }

  if (nidn.length < 4 || nidn.length > 30) {
    return {
      status: 400,
      body: { error: 'NIDN wajib diisi (4–30 karakter).' },
    };
  }

  if (
    password.length < 8 ||
    !/[A-Za-z]/.test(password) ||
    !/[0-9]/.test(password)
  ) {
    return {
      status: 400,
      body: {
        error: 'Kata sandi minimal 8 karakter dan mengandung huruf serta angka.',
      },
    };
  }

  await deps.recordAttempt(ipBucket);

  const created = await deps.createPendingAdvisorUser({
    email,
    password,
    fullName,
    nidn,
  });

  if (created.isDuplicate) {
    return {
      status: 409,
      body: {
        error:
          'Email ini sudah terdaftar. Gunakan email lain atau masuk dengan akun yang sudah ada.',
      },
    };
  }

  if (!created.userId) {
    return {
      status: 500,
      body: {
        error:
          created.errorMessage ??
          'Pendaftaran akun Dosen PA gagal diproses oleh server.',
      },
    };
  }

  return {
    status: 201,
    body: {
      user_id: created.userId,
      email,
      approval_status: 'PENDING',
      requires_email_verification: false,
      message:
        'Pendaftaran berhasil dikirim. Akun Dosen PA Anda menunggu verifikasi dan persetujuan Admin sebelum dapat mengakses data mahasiswa.',
    },
  };
}
