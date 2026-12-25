import { createClient } from '@supabase/supabase-js';
import {
  handleCreateStudentAccount,
  type ProvisioningDeps,
  type ProvisioningEnv,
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

  // Client anon hanya dipakai untuk memverifikasi JWT pemanggil (session Admin
  // di client Flutter tidak pernah berubah).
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

  // Client service_role hanya hidup di sisi server Edge Function.
  const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false,
    },
  });

  const deps: ProvisioningDeps = {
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
        nim: data.nim as string,
      };
    },

    async isRespondentLinked(respondentId: string) {
      const { data, error } = await serviceClient
        .from('student_accounts')
        .select('user_id')
        .eq('respondent_id', respondentId)
        .maybeSingle();
      if (error) {
        throw new Error(error.message);
      }
      return data !== null;
    },

    async createStudentAuthUser({ email, fullName }) {
      const { data, error } = await serviceClient.auth.admin.createUser({
        email,
        email_confirm: false,
        app_metadata: { provisioned_role: 'student' },
        user_metadata: { full_name: fullName },
      });

      if (error || !data.user) {
        const lower = (error?.message ?? '').toLowerCase();
        const isDuplicateEmail =
          lower.includes('already') ||
          lower.includes('exists') ||
          lower.includes('registered');
        return {
          errorMessage: error?.message ?? 'Gagal membuat user Auth.',
          isDuplicateEmail,
        };
      }

      return { userId: data.user.id };
    },

    async ensureStudentProfileAndLink({ userId, fullName, respondentId, linkedBy }) {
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
          is_active: true,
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

    async sendInviteEmail({ email, fullName, redirectTo }) {
      const { error } = await serviceClient.auth.admin.inviteUserByEmail(email, {
        data: { full_name: fullName },
        ...(redirectTo ? { redirectTo } : {}),
      });
      if (error) {
        return { sent: false, errorMessage: error.message };
      }
      return { sent: true };
    },

    async generateInviteLink({ email, redirectTo }) {
      const { data, error } = await serviceClient.auth.admin.generateLink({
        type: 'invite',
        email,
        ...(redirectTo ? { options: { redirectTo } } : {}),
      });
      if (error) {
        return { errorMessage: error.message };
      }
      return { actionLink: data.properties?.action_link };
    },
  };

  const env: ProvisioningEnv = {
    smtpEnabled: Deno.env.get('ADVISIGHT_AUTH_SMTP_ENABLED') === 'true',
    allowReturnSetupLink:
      Deno.env.get('ADVISIGHT_ALLOW_RETURN_SETUP_LINK') === 'true',
    redirectTo: Deno.env.get('ADVISIGHT_AUTH_REDIRECT_URL') ?? undefined,
  };

  try {
    const result = await handleCreateStudentAccount(authHeader, rawBody, deps, env);
    return jsonResponse(result.status, result.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan internal saat provisioning akun mahasiswa.',
    });
  }
});
