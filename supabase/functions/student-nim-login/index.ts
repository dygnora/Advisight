import { createClient } from '@supabase/supabase-js';
import { handleStudentNimLogin, type NimLoginDeps } from './handler.ts';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const MAX_FAILED_ATTEMPTS = 5;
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
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse(500, {
      error: 'Konfigurasi server autentikasi belum lengkap.',
    });
  }

  let rawBody: unknown;
  try {
    rawBody = await req.json();
  } catch {
    return jsonResponse(400, { error: 'NIM atau kata sandi tidak valid.' });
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

  const deps: NimLoginDeps = {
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
          return {
            isLocked: true,
            retryAfterSeconds: Math.ceil((until - Date.now()) / 1000),
          };
        }
      }
      return { isLocked: false };
    },

    async recordFailure(attemptKey: string) {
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
        nextCount >= MAX_FAILED_ATTEMPTS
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

    async clearFailures(attemptKey: string) {
      await serviceClient
        .from('auth_login_attempts')
        .delete()
        .eq('attempt_key', attemptKey);
    },

    async findStudentByNim(nim: string) {
      const { data: rows, error } = await serviceClient
        .from('student_accounts')
        .select('user_id, respondent_id, login_nim, is_active, initial_password_change_recommended')
        .eq('login_nim', nim);

      if (error || !rows || rows.length === 0) {
        return { ambiguous: false, account: null };
      }
      if (rows.length > 1) {
        return { ambiguous: true, account: null };
      }

      const row = rows[0];
      const userId = row.user_id as string;

      const [{ data: profile }, { data: authData, error: authErr }] =
        await Promise.all([
          serviceClient
            .from('profiles')
            .select('role')
            .eq('id', userId)
            .maybeSingle(),
          serviceClient.auth.admin.getUserById(userId),
        ]);

      if (authErr || !authData.user?.email || !profile) {
        return { ambiguous: false, account: null };
      }

      return {
        ambiguous: false,
        account: {
          userId,
          respondentId: row.respondent_id as string,
          loginNim: row.login_nim as string,
          role: profile.role as string,
          isActive: Boolean(row.is_active),
          initialPasswordChangeRecommended: Boolean(
            row.initial_password_change_recommended,
          ),
          internalEmail: authData.user.email,
        },
      };
    },

    async signInWithInternalCredentials({ internalEmail, password }) {
      const ephemeralClient = createClient(supabaseUrl, anonKey, {
        auth: {
          autoRefreshToken: false,
          persistSession: false,
          detectSessionInUrl: false,
        },
      });
      const { data, error } = await ephemeralClient.auth.signInWithPassword({
        email: internalEmail,
        password,
      });
      if (error || !data.session) {
        return { invalidCredentials: true };
      }
      return {
        session: {
          access_token: data.session.access_token,
          refresh_token: data.session.refresh_token,
          expires_in: data.session.expires_in ?? 3600,
          token_type: data.session.token_type ?? 'bearer',
        },
      };
    },

    async reconcileInitialPasswordChanged(userId: string) {
      const { error } = await serviceClient
        .from('student_accounts')
        .update({
          initial_password_change_recommended: false,
          password_changed_at: new Date().toISOString(),
        })
        .eq('user_id', userId)
        .eq('initial_password_change_recommended', true);
      return !error;
    },
  };

  try {
    const res = await handleStudentNimLogin(rawBody, clientIpKey, deps);
    return jsonResponse(res.status, res.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan saat memproses autentikasi NIM.',
    });
  }
});
