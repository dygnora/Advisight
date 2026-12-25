export interface NimLoginPayload {
  nim?: unknown;
  password?: unknown;
}

export interface StudentLoginAccountRecord {
  userId: string;
  respondentId: string;
  loginNim: string;
  role: string;
  isActive: boolean;
  initialPasswordChangeRecommended: boolean;
  internalEmail: string;
}

export interface AttemptLockState {
  isLocked: boolean;
  retryAfterSeconds?: number;
}

export interface AuthSessionTokens {
  access_token: string;
  refresh_token: string;
  expires_in: number;
  token_type: string;
}

export interface NimLoginDeps {
  checkRateLimit(attemptKey: string): Promise<AttemptLockState>;
  recordFailure(attemptKey: string): Promise<AttemptLockState>;
  clearFailures(attemptKey: string): Promise<void>;
  findStudentByNim(nim: string): Promise<{
    ambiguous: boolean;
    account: StudentLoginAccountRecord | null;
  }>;
  signInWithInternalCredentials(input: {
    internalEmail: string;
    password: string;
  }): Promise<{ session?: AuthSessionTokens; invalidCredentials?: boolean; error?: string }>;
  reconcileInitialPasswordChanged?(userId: string): Promise<boolean>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

const NIM_REGEX = /^[A-Za-z0-9._-]{4,32}$/;
const GENERIC_INVALID_MESSAGE = 'NIM atau kata sandi tidak valid.';

export async function handleStudentNimLogin(
  rawBody: unknown,
  clientIpKey: string,
  deps: NimLoginDeps,
): Promise<HandlerHttpResponse> {
  if (!rawBody || typeof rawBody !== 'object') {
    return { status: 400, body: { error: GENERIC_INVALID_MESSAGE } };
  }

  const payload = rawBody as NimLoginPayload;
  // Perlakukan NIM ketat sebagai string agar angka nol di awal tidak hilang.
  const nim = typeof payload.nim === 'string' ? payload.nim.trim() : '';
  const password = typeof payload.password === 'string' ? payload.password : '';

  if (!NIM_REGEX.test(nim) || password.trim().length === 0) {
    return { status: 400, body: { error: GENERIC_INVALID_MESSAGE } };
  }

  const nimBucket = `nim:${nim.toLowerCase()}`;
  const ipBucket = `ip:${clientIpKey}`;

  const [nimLock, ipLock] = await Promise.all([
    deps.checkRateLimit(nimBucket),
    deps.checkRateLimit(ipBucket),
  ]);

  if (nimLock.isLocked || ipLock.isLocked) {
    return {
      status: 429,
      body: {
        error:
          'Terlalu banyak percobaan masuk gagal. Silakan tunggu beberapa menit sebelum mencoba kembali.',
      },
    };
  }

  const lookup = await deps.findStudentByNim(nim);
  if (lookup.ambiguous || !lookup.account || lookup.account.role !== 'student') {
    await Promise.all([deps.recordFailure(nimBucket), deps.recordFailure(ipBucket)]);
    return { status: 401, body: { error: GENERIC_INVALID_MESSAGE } };
  }

  const account = lookup.account;
  const authRes = await deps.signInWithInternalCredentials({
    internalEmail: account.internalEmail,
    password,
  });

  if (!authRes.session) {
    await Promise.all([deps.recordFailure(nimBucket), deps.recordFailure(ipBucket)]);
    return { status: 401, body: { error: GENERIC_INVALID_MESSAGE } };
  }

  if (!account.isActive) {
    return {
      status: 403,
      body: {
        error: 'Akun mahasiswa Anda sedang dinonaktifkan. Hubungi Admin Advisight.',
      },
    };
  }

  await Promise.all([deps.clearFailures(nimBucket), deps.clearFailures(ipBucket)]);

  let initialReminder = account.initialPasswordChangeRecommended;
  if (
    initialReminder &&
    password.trim() !== account.loginNim.trim() &&
    deps.reconcileInitialPasswordChanged
  ) {
    try {
      const reconciled = await deps.reconcileInitialPasswordChanged(account.userId);
      if (reconciled) {
        initialReminder = false;
      }
    } catch {
      // Rekonsiliasi bersifat best-effort agar login yang valid tetap berjalan.
    }
  }

  // Jangan pernah mengembalikan internalEmail ataupun password.
  return {
    status: 200,
    body: {
      access_token: authRes.session.access_token,
      refresh_token: authRes.session.refresh_token,
      expires_in: authRes.session.expires_in,
      token_type: authRes.session.token_type,
      user_id: account.userId,
      respondent_id: account.respondentId,
      login_nim: account.loginNim,
      initial_password_change_recommended: initialReminder,
    },
  };
}
