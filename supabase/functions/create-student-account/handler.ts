export type StudentActivationItemStatus =
  | 'ACTIVATED'
  | 'ALREADY_LINKED'
  | 'NOT_FOUND'
  | 'INVALID_NIM'
  | 'DUPLICATE_NIM'
  | 'FAILED';

export interface StudentActivationPayload {
  respondent_id?: unknown;
  respondent_ids?: unknown;
}

export interface ActivationRespondent {
  id: string;
  full_name: string;
  nim: string;
}

export interface BulkActivationItemResult {
  respondent_id: string;
  nim?: string;
  full_name?: string;
  status: StudentActivationItemStatus;
  message: string;
  user_id?: string;
}

export interface ActivationDeps {
  getCallerUserId(authHeader: string): Promise<{ userId: string | null; error?: string }>;
  isAdminUser(userId: string): Promise<boolean>;
  findRespondentById(respondentId: string): Promise<ActivationRespondent | null>;
  countRespondentsWithNim(nim: string): Promise<number>;
  isRespondentLinked(respondentId: string): Promise<boolean>;
  isLoginNimLinked(nim: string): Promise<boolean>;
  createStudentAuthUser(input: {
    internalEmail: string;
    passwordNim: string;
    fullName: string;
  }): Promise<{ userId?: string; errorMessage?: string; isDuplicate?: boolean }>;
  ensureStudentProfileAndLink(input: {
    userId: string;
    fullName: string;
    respondentId: string;
    loginNim: string;
    linkedBy: string;
  }): Promise<{ ok: boolean; errorMessage?: string; isConflict?: boolean }>;
  deleteAuthUser(userId: string): Promise<void>;
}

export interface HandlerHttpResponse {
  status: number;
  body: Record<string, unknown>;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const NIM_REGEX = /^[A-Za-z0-9._-]{4,32}$/;
const MAX_BATCH_SIZE = 200;

export function buildInternalStudentAuthEmail(respondentId: string): string {
  return `stu.${respondentId.toLowerCase()}@students.advisight.internal`;
}

export async function handleActivateStudentAccounts(
  authHeader: string | null,
  rawBody: unknown,
  deps: ActivationDeps,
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
      body: {
        error: 'Akses ditolak. Hanya Admin yang dapat mengaktifkan akun mahasiswa.',
      },
    };
  }

  if (!rawBody || typeof rawBody !== 'object') {
    return {
      status: 400,
      body: { error: 'Payload JSON tidak valid.' },
    };
  }

  const payload = rawBody as StudentActivationPayload;
  const rawList: string[] = [];

  if (Array.isArray(payload.respondent_ids)) {
    for (const item of payload.respondent_ids) {
      if (typeof item === 'string' && item.trim().length > 0) {
        rawList.push(item.trim());
      }
    }
  } else if (typeof payload.respondent_id === 'string' && payload.respondent_id.trim().length > 0) {
    rawList.push(payload.respondent_id.trim());
  }

  const uniqueIds = Array.from(new Set(rawList));
  if (uniqueIds.length === 0) {
    return {
      status: 400,
      body: { error: 'Pilih minimal satu respondent_id mahasiswa untuk diaktivasi.' },
    };
  }

  if (uniqueIds.length > MAX_BATCH_SIZE) {
    return {
      status: 400,
      body: { error: `Maksimal ${MAX_BATCH_SIZE} mahasiswa per batch aktivasi.` },
    };
  }

  const results: BulkActivationItemResult[] = [];

  for (const respondentId of uniqueIds) {
    if (!UUID_REGEX.test(respondentId)) {
      results.push({
        respondent_id: respondentId,
        status: 'FAILED',
        message: 'Format UUID responden tidak valid.',
      });
      continue;
    }

    const respondent = await deps.findRespondentById(respondentId);
    if (!respondent) {
      results.push({
        respondent_id: respondentId,
        status: 'NOT_FOUND',
        message: 'Data responden AkademikQ tidak ditemukan.',
      });
      continue;
    }

    // Pertahankan NIM sebagai string persis (tidak dikonversi ke angka).
    const cleanNim = typeof respondent.nim === 'string' ? respondent.nim.trim() : '';
    if (!NIM_REGEX.test(cleanNim)) {
      results.push({
        respondent_id: respondent.id,
        nim: cleanNim,
        full_name: respondent.full_name,
        status: 'INVALID_NIM',
        message: 'Format NIM responden tidak memenuhi syarat aktivasi akun.',
      });
      continue;
    }

    const alreadyLinked = await deps.isRespondentLinked(respondent.id);
    if (alreadyLinked) {
      results.push({
        respondent_id: respondent.id,
        nim: cleanNim,
        full_name: respondent.full_name,
        status: 'ALREADY_LINKED',
        message: 'Akun mahasiswa sudah aktif dan terhubung dengan responden ini.',
      });
      continue;
    }

    const nimCount = await deps.countRespondentsWithNim(cleanNim);
    if (nimCount > 1) {
      results.push({
        respondent_id: respondent.id,
        nim: cleanNim,
        full_name: respondent.full_name,
        status: 'DUPLICATE_NIM',
        message: 'Terdapat duplikasi NIM pada data responden; perbaiki data terlebih dahulu.',
      });
      continue;
    }

    const nimAlreadyUsed = await deps.isLoginNimLinked(cleanNim);
    if (nimAlreadyUsed) {
      results.push({
        respondent_id: respondent.id,
        nim: cleanNim,
        full_name: respondent.full_name,
        status: 'DUPLICATE_NIM',
        message: 'NIM ini sudah terhubung dengan akun mahasiswa lain.',
      });
      continue;
    }

    const internalEmail = buildInternalStudentAuthEmail(respondent.id);

    // Password awal = string NIM (hanya dikirim ke Auth API saat provisioning,
    // tidak pernah disimpan plaintext ke DB atau log, dan tidak dikembalikan ke client).
    const authRes = await deps.createStudentAuthUser({
      internalEmail,
      passwordNim: cleanNim,
      fullName: respondent.full_name,
    });

    if (!authRes.userId) {
      results.push({
        respondent_id: respondent.id,
        nim: cleanNim,
        full_name: respondent.full_name,
        status: authRes.isDuplicate ? 'ALREADY_LINKED' : 'FAILED',
        message: authRes.isDuplicate
          ? 'Akun autentikasi untuk responden ini sudah terdaftar.'
          : (authRes.errorMessage ?? 'Gagal membuat akun autentikasi mahasiswa.'),
      });
      continue;
    }

    const newlyCreatedUserId = authRes.userId;
    const linkRes = await deps.ensureStudentProfileAndLink({
      userId: newlyCreatedUserId,
      fullName: respondent.full_name,
      respondentId: respondent.id,
      loginNim: cleanNim,
      linkedBy: caller.userId,
    });

    if (!linkRes.ok) {
      try {
        await deps.deleteAuthUser(newlyCreatedUserId);
      } catch {
        // Isolasi agar batch tetap berjalan bersih bagi responden lainnya.
      }

      results.push({
        respondent_id: respondent.id,
        nim: cleanNim,
        full_name: respondent.full_name,
        status: linkRes.isConflict ? 'ALREADY_LINKED' : 'FAILED',
        message: linkRes.isConflict
          ? 'Responden atau NIM sudah diaktivasi secara bersamaan; aktivasi duplikat dibatalkan.'
          : (linkRes.errorMessage ?? 'Gagal menautkan akun mahasiswa ke responden.'),
      });
      continue;
    }

    results.push({
      respondent_id: respondent.id,
      nim: cleanNim,
      full_name: respondent.full_name,
      status: 'ACTIVATED',
      user_id: newlyCreatedUserId,
      message: 'Akun diaktifkan. Mahasiswa dapat masuk menggunakan NIM sebagai username dan password awal.',
    });
  }

  const activatedCount = results.filter((r) => r.status === 'ACTIVATED').length;
  const alreadyLinkedCount = results.filter((r) => r.status === 'ALREADY_LINKED').length;
  const failedCount = results.length - activatedCount - alreadyLinkedCount;

  // Pertahankan kompatibilitas respons single maupun bulk untuk Flutter:
  // Jika single request gagal mutlak (NOT_FOUND/INVALID_NIM/DUPLICATE_NIM/FAILED) -> kembalikan 4xx/5xx agar single dialog jelas,
  // namun untuk batch >1 selalu kembalikan 200 dengan ringkasan per mahasiswa.
  const isSingleRequest =
    !Array.isArray(payload.respondent_ids) && typeof payload.respondent_id === 'string';
  if (isSingleRequest && results.length === 1) {
    const first = results[0];
    if (first.status === 'NOT_FOUND') {
      return { status: 404, body: { error: first.message, results } };
    }
    if (first.status === 'ALREADY_LINKED' || first.status === 'DUPLICATE_NIM') {
      return { status: 409, body: { error: first.message, results } };
    }
    if (first.status === 'INVALID_NIM' || first.status === 'FAILED') {
      return { status: 400, body: { error: first.message, results } };
    }
    return {
      status: 201,
      body: {
        user_id: first.user_id,
        respondent_id: first.respondent_id,
        login_nim: first.nim,
        message: first.message,
        total_requested: 1,
        activated_count: 1,
        already_linked_count: 0,
        failed_count: 0,
        results,
      },
    };
  }

  return {
    status: 200,
    body: {
      total_requested: results.length,
      activated_count: activatedCount,
      already_linked_count: alreadyLinkedCount,
      failed_count: failedCount,
      message:
        `Aktivasi selesai: ${activatedCount} diaktifkan, ` +
        `${alreadyLinkedCount} sudah terhubung, ${failedCount} gagal.`,
      results,
    },
  };
}
