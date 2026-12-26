import { createClient } from '@supabase/supabase-js';
import {
  handleAdminDeleteAdvisor,
  type AdminDeleteAdvisorDeps,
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

  const deps: AdminDeleteAdvisorDeps = {
    async getCaller(authHeader: string) {
      const jwt = authHeader.replace(/^Bearer\s+/i, '').trim();
      if (!jwt) {
        return { caller: null, error: 'Token autentikasi kosong.' };
      }

      const { data: userData, error: userErr } =
        await serviceClient.auth.getUser(jwt);
      if (userErr || !userData.user?.id || !userData.user.email) {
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
          email: userData.user.email,
          role: (profile?.role as string | undefined) ?? '',
        },
      };
    },

    async verifyAdminPassword({ email, password }) {
      const ephemeralClient = createClient(supabaseUrl, anonKey, {
        auth: {
          autoRefreshToken: false,
          persistSession: false,
          detectSessionInUrl: false,
        },
      });
      const { data, error } = await ephemeralClient.auth.signInWithPassword({
        email,
        password,
      });
      return !error && Boolean(data.session);
    },

    async getTargetRole(userId: string) {
      const { data } = await serviceClient
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
      return (data?.role as string | undefined) ?? null;
    },

    async deleteAdvisorAssignments(advisorUserId: string) {
      const { data, error } = await serviceClient
        .from('advisor_student_assignments')
        .delete()
        .eq('advisor_id', advisorUserId)
        .select('id');
      if (error) {
        throw new Error(error.message);
      }
      return Array.isArray(data) ? data.length : 0;
    },

    async deleteAdvisorConsultations(advisorUserId: string) {
      const { error } = await serviceClient
        .from('fc_consultation_records')
        .delete()
        .eq('advisor_id', advisorUserId);
      if (error) {
        throw new Error(error.message);
      }
    },

    async deleteAdvisorAuthUser(advisorUserId: string) {
      const { error } =
        await serviceClient.auth.admin.deleteUser(advisorUserId);
      if (error) {
        return { ok: false, errorMessage: error.message };
      }
      return { ok: true };
    },
  };

  try {
    const res = await handleAdminDeleteAdvisor(
      req.headers.get('authorization'),
      rawBody,
      deps,
    );
    return jsonResponse(res.status, res.body);
  } catch {
    return jsonResponse(500, {
      error: 'Terjadi kesalahan saat menghapus akun Dosen PA.',
    });
  }
});
