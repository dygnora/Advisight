import { createClient } from '@supabase/supabase-js';
import { handleRegisterAdvisor, type RegisterAdvisorDeps } from './handler.ts';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const MAX_ATTEMPTS = 10;
const WINDOW_MS = 15 * 60 * 1000;

function jsonResponse(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      'Content-Type': 'application/json',
    },
  });
}

async function sha256Short(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(digest))
    .slice(0, 12)
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS_HEADERS });
  }

  if (req.method !== 'POST') {
    return jsonResponse(405, { error: 'Method not allowed. Gunakan POST.' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse(500, {
      error: 'Konfigurasi server autentikasi belum lengkap.',
    });
  }

  let rawBody: unknown;
  try {
    rawBody = await req.json();
  } catch {
    return jsonResponse(400, { error: 'Payload JSON tidak valid.' });
  }

  const forwarded = req.headers.get('x-forwarded-for') ?? 'unknown';
  const clientIpKey = await sha256Short(forwarded.split(',')[0].trim());

  const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false,
    },
  });

  const deps: RegisterAdvisorDeps = {
    async checkRateLimit(attemptKey: string) {
      const { data } = await serviceClient
        .from('auth_login_attempts')
        .select('failed_count, window_started_at, locked_until')
        .eq('attempt_key', attemptKey)
        .maybeSingle();
      if (!data) return { isLocked: false };
      if (data.locked_until) {
        const until = new Date(data.locked_until as string).getTime();
        if (until > Date.now()) {
          return { isLocked: true };
        }
      }
      return { isLocked: false };
    },

    async recordAttempt(attemptKey: string) {
      const now = Date.now();
      const { data } = await serviceClient
        .from('auth_login_attempts')
        .select('failed_count, window_started_at')
        .eq('attempt_key', attemptKey)
        .maybeSingle();

      let nextCount = 1;
      let windowStarted = new Date(now).toISOString();
      if (data) {
        const startedMs = new Date(data.window_started_at as string).getTime();
        if (now - startedMs <= WINDOW_MS) {
          nextCount = (data.failed_count as number) + 1;
          windowStarted = data.window_started_at as string;
        }
      }

      const lockedUntil =
        nextCount >= MAX_ATTEMPTS
          ? new Date(now + WINDOW_MS).toISOString()
          : null;

      await serviceClient.from('auth_login_attempts').upsert(
        {
          attempt_key: attemptKey,
          failed_count: nextCount,
          window_started_at: windowStarted,
          locked_until: lockedUntil,
        },
        { onConflict: 'attempt_key' },
      );

      return { isLocked: lockedUntil !== null };
    },

    async createPendingAdvisorUser({ email, password, fullName, nidn }) {
      // Tidak mengirim email konfirmasi/aktivasi; trigger handle_new_user()
      // otomatis menetapkan role='advisor' dan status='PENDING' untuk ditinjau Admin.
      const { data, error } = await serviceClient.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          full_name: fullName,
          identity_note: nidn,
        },
      });

      if (error || !data.user) {
        const lower = (error?.message ?? '').toLowerCase();
        const isDuplicate =
          lower.includes('already') ||
          lower.includes('exists') ||
          lower.includes('registered');
        return {
          isDuplicate,
          errorMessage: error?.message ?? 'Gagal membuat akun Dosen PA.',
        };
      }

      return { userId: data.user.id };
    },
  };

  try {
    const res = await handleRegisterAdvisor(rawBody, clientIpKey, deps);
    return jsonResponse(res.status, res.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan saat memproses pendaftaran Dosen PA.',
    });
  }
});
