import { createClient } from '@supabase/supabase-js';
import {
  handleActivateStudentAccounts,
  type ActivationDeps,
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
    return jsonResponse(500, {
      error: 'Konfigurasi environment Supabase Edge Function belum lengkap.',
    });
  }

  let rawBody: unknown;
  try {
    rawBody = await req.json();
  } catch {
    return jsonResponse(400, { error: 'Body JSON tidak dapat dibaca.' });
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

  const deps: ActivationDeps = {
    async getCallerUserId(header: string) {
      const token = header.replace(/^Bearer\s+/i, '').trim();
      const { data, error } = await callerAuthClient.auth.getUser(token);
      if (error || !data.user) {
        return { userId: null, error: 'Token Admin tidak valid.' };
      }
      return { userId: data.user.id };
    },

    async isAdminUser(userId: string) {
      const { data, error } = await serviceClient
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
      if (error || !data) return false;
      return data.role === 'admin';
    },

    async findRespondentById(respondentId: string) {
      const { data, error } = await serviceClient
        .from('respondents')
        .select('id, full_name, nim')
        .eq('id', respondentId)
        .maybeSingle();
      if (error || !data) return null;
      return {
        id: data.id as string,
        full_name: data.full_name as string,
        nim: String(data.nim ?? ''),
      };
    },

    async countRespondentsWithNim(nim: string) {
      const { count, error } = await serviceClient
        .from('respondents')
        .select('id', { count: 'exact', head: true })
        .eq('nim', nim);
      if (error) throw new Error(error.message);
      return count ?? 0;
    },

    async isRespondentLinked(respondentId: string) {
      const { data, error } = await serviceClient
        .from('student_accounts')
        .select('user_id')
        .eq('respondent_id', respondentId)
        .maybeSingle();
      if (error) throw new Error(error.message);
      return data !== null;
    },

    async isLoginNimLinked(nim: string) {
      const { data, error } = await serviceClient
        .from('student_accounts')
        .select('user_id')
        .eq('login_nim', nim)
        .maybeSingle();
      if (error) throw new Error(error.message);
      return data !== null;
    },

    async createStudentAuthUser({ internalEmail, passwordNim, fullName }) {
      const { data, error } = await serviceClient.auth.admin.createUser({
        email: internalEmail,
        password: passwordNim,
        email_confirm: true,
        app_metadata: { provisioned_role: 'student' },
        user_metadata: { full_name: fullName },
      });

      if (error || !data.user) {
        const lower = (error?.message ?? '').toLowerCase();
        const isDuplicate =
          lower.includes('already') ||
          lower.includes('exists') ||
          lower.includes('registered');
        return {
          errorMessage: error?.message ?? 'Gagal membuat user Auth.',
          isDuplicate,
        };
      }

      return { userId: data.user.id };
    },

    async ensureStudentProfileAndLink({
      userId,
      fullName,
      respondentId,
      loginNim,
      linkedBy,
    }) {
      const { error: profileErr } = await serviceClient
        .from('profiles')
        .upsert(
          {
            id: userId,
            full_name: fullName,
            role: 'student',
          },
          { onConflict: 'id' },
        );

      if (profileErr) {
        return { ok: false, errorMessage: profileErr.message };
      }

      const { error: linkErr } = await serviceClient
        .from('student_accounts')
        .insert({
          user_id: userId,
          respondent_id: respondentId,
          login_nim: loginNim,
          is_active: true,
          initial_password_change_recommended: true,
          linked_by: linkedBy,
        });

      if (linkErr) {
        return {
          ok: false,
          errorMessage: linkErr.message,
          isConflict: linkErr.code === '23505',
        };
      }

      return { ok: true };
    },

    async deleteAuthUser(userId: string) {
      await serviceClient.auth.admin.deleteUser(userId);
    },
  };

  try {
    const result = await handleActivateStudentAccounts(authHeader, rawBody, deps);
    return jsonResponse(result.status, result.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan internal saat aktivasi akun mahasiswa.',
    });
  }
});
