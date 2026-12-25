import { createClient } from '@supabase/supabase-js';
import {
  handleStudentChangePassword,
  type ChangePasswordDeps,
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
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse(500, { error: 'Konfigurasi server belum lengkap.' });
  }

  let rawBody: unknown;
  try {
    rawBody = await req.json();
  } catch {
    return jsonResponse(400, { error: 'Payload JSON tidak valid.' });
  }

  const authHeader = req.headers.get('Authorization');

  const callerAuthClient = createClient(supabaseUrl, anonKey, {
    global: {
      headers: authHeader ? { Authorization: authHeader } : {},
    },
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false,
    },
  });

  const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false,
    },
  });

  const deps: ChangePasswordDeps = {
    async getCallerUserId(header: string) {
      const token = header.replace(/^Bearer\s+/i, '').trim();
      const { data, error } = await callerAuthClient.auth.getUser(token);
      if (error || !data.user) {
        return { userId: null, error: 'Token sesi tidak valid.' };
      }
      return { userId: data.user.id };
    },

    async getStudentSecurityAccount(userId: string) {
      const [{ data: profile }, { data: sa }, { data: authData, error: authErr }] =
        await Promise.all([
          serviceClient.from('profiles').select('role').eq('id', userId).maybeSingle(),
          serviceClient
            .from('student_accounts')
            .select('login_nim, is_active')
            .eq('user_id', userId)
            .maybeSingle(),
          serviceClient.auth.admin.getUserById(userId),
        ]);

      if (authErr || !authData.user?.email || !profile || !sa) {
        return null;
      }

      return {
        userId,
        role: profile.role as string,
        isActive: Boolean(sa.is_active),
        loginNim: sa.login_nim as string,
        internalEmail: authData.user.email,
      };
    },

    async verifyCurrentPassword({ internalEmail, currentPassword }) {
      const verifyClient = createClient(supabaseUrl, anonKey, {
        auth: {
          autoRefreshToken: false,
          persistSession: false,
          detectSessionInUrl: false,
        },
      });
      const { error } = await verifyClient.auth.signInWithPassword({
        email: internalEmail,
        password: currentPassword,
      });
      return !error;
    },

    async updateAuthPassword({ userId, newPassword }) {
      const { error } = await serviceClient.auth.admin.updateUserById(userId, {
        password: newPassword,
      });
      if (error) {
        return { ok: false, errorMessage: error.message };
      }
      return { ok: true };
    },

    async markInitialPasswordChanged(userId: string) {
      const changedAt = new Date().toISOString();
      const { error } = await serviceClient
        .from('student_accounts')
        .update({
          initial_password_change_recommended: false,
          password_changed_at: changedAt,
        })
        .eq('user_id', userId);
      if (error) {
        return { ok: false, errorMessage: error.message };
      }
      return { ok: true, changedAt };
    },
  };

  try {
    const res = await handleStudentChangePassword(authHeader, rawBody, deps);
    return jsonResponse(res.status, res.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan internal saat memperbarui kata sandi.',
    });
  }
});
