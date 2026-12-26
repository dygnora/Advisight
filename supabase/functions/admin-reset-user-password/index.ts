import { createClient } from '@supabase/supabase-js';
import {
  handleAdminResetUserPassword,
  type AdminResetPasswordDeps,
} from './handler.ts';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      'Content-Type': 'application/json',
    },
  });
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

  const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false,
    },
  });

  const deps: AdminResetPasswordDeps = {
    async getCaller(authHeader: string) {
      const jwt = authHeader.replace(/^Bearer\s+/i, '').trim();
      if (!jwt) {
        return { caller: null, error: 'Token autentikasi kosong.' };
      }

      const { data: userData, error: userErr } =
        await serviceClient.auth.getUser(jwt);
      if (userErr || !userData.user?.id) {
        return {
          caller: null,
          error: userErr?.message ?? 'Sesi Admin tidak valid.',
        };
      }

      const { data: profile } = await serviceClient
        .from('profiles')
        .select('role')
        .eq('id', userData.user.id)
        .maybeSingle();

      return {
        caller: {
          userId: userData.user.id,
          role: (profile?.role as string | undefined) ?? '',
        },
      };
    },

    async getTargetAccount(userId: string) {
      const { data: profile } = await serviceClient
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();

      const role = profile?.role as string | undefined;
      if (!role) return null;

      let loginNim: string | undefined;
      if (role === 'student') {
        const { data: studentRow } = await serviceClient
          .from('student_accounts')
          .select('login_nim')
          .eq('user_id', userId)
          .maybeSingle();
        loginNim = studentRow?.login_nim as string | undefined;
      }

      return {
        userId,
        role,
        loginNim,
      };
    },

    async updateAuthUserPassword({ userId, newPassword }) {
      const { error } = await serviceClient.auth.admin.updateUserById(userId, {
        password: newPassword,
      });
      if (error) {
        return { ok: false, errorMessage: error.message };
      }
      return { ok: true };
    },

    async syncStudentPasswordStatus({ userId, isBackToInitialNim }) {
      await serviceClient
        .from('student_accounts')
        .update({
          initial_password_change_recommended: isBackToInitialNim,
          password_changed_at: isBackToInitialNim
            ? null
            : new Date().toISOString(),
        })
        .eq('user_id', userId);
    },
  };

  try {
    const res = await handleAdminResetUserPassword(
      req.headers.get('authorization'),
      rawBody,
      deps,
    );
    return jsonResponse(res.status, res.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan saat memperbarui kata sandi pengguna.',
    });
  }
});
