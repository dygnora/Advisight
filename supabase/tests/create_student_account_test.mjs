import test from 'node:test';
import assert from 'node:assert/strict';
import { handleCreateStudentAccount } from '../functions/create-student-account/handler.ts';

const VALID_RESPONDENT_ID = '52826568-fbf9-454c-9735-cb780e81dccb';
const VALID_ADMIN_ID = 'ec058553-cac5-4c0d-947a-dd08dba1cf2e';
const CREATED_STUDENT_ID = '11111111-2222-4333-8444-555555555555';

function makeDeps(overrides = {}) {
  const deletedUsers = [];
  const deps = {
    async getCallerUserId() {
      return { userId: VALID_ADMIN_ID };
    },
    async isAdminUser() {
      return true;
    },
    async findRespondentById(respondentId) {
      if (respondentId !== VALID_RESPONDENT_ID) return null;
      return {
        id: VALID_RESPONDENT_ID,
        full_name: 'Aditiya Surya Putra',
        nim: '1124160148',
      };
    },
    async isRespondentLinked() {
      return false;
    },
    async createStudentAuthUser() {
      return { userId: CREATED_STUDENT_ID };
    },
    async ensureStudentProfileAndLink() {
      return { ok: true };
    },
    async deleteAuthUser(userId) {
      deletedUsers.push(userId);
    },
    async sendInviteEmail() {
      return { sent: true };
    },
    async generateInviteLink() {
      return { actionLink: 'https://example.supabase.co/auth/v1/verify?token=one-time' };
    },
    ...overrides,
  };
  return { deps, deletedUsers };
}

test('1. Rejects missing Bearer Authorization header with 401', async () => {
  const { deps } = makeDeps();
  const res = await handleCreateStudentAccount(
    null,
    { respondent_id: VALID_RESPONDENT_ID, email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 401);
});

test('2. Rejects non-Admin caller (PA / Student / Interviewer) with 403', async () => {
  const { deps } = makeDeps({ isAdminUser: async () => false });
  const res = await handleCreateStudentAccount(
    'Bearer non-admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 403);
});

test('3. Rejects invalid UUID or invalid email with 400', async () => {
  const { deps } = makeDeps();
  const badUuid = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: 'not-a-uuid', email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(badUuid.status, 400);

  const badEmail = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'invalid-email' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(badEmail.status, 400);
});

test('4. Rejects missing AkademikQ respondent (404) without creating auth user', async () => {
  let authCreated = false;
  const { deps } = makeDeps({
    createStudentAuthUser: async () => {
      authCreated = true;
      return { userId: CREATED_STUDENT_ID };
    },
  });
  const res = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    {
      respondent_id: '99999999-9999-4999-8999-999999999999',
      email: 'unknown@global.ac.id',
    },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 404);
  assert.equal(authCreated, false);
});

test('5. Rejects already-linked respondent (409) to enforce 1:1 relation', async () => {
  let authCreated = false;
  const { deps } = makeDeps({
    isRespondentLinked: async () => true,
    createStudentAuthUser: async () => {
      authCreated = true;
      return { userId: CREATED_STUDENT_ID };
    },
  });
  const res = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 409);
  assert.equal(authCreated, false);
});

test('6. Rejects duplicate Auth email (409) cleanly without DB linking', async () => {
  let linkCalled = false;
  const { deps } = makeDeps({
    createStudentAuthUser: async () => ({ isDuplicateEmail: true }),
    ensureStudentProfileAndLink: async () => {
      linkCalled = true;
      return { ok: true };
    },
  });
  const res = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'existing@global.ac.id' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 409);
  assert.equal(linkCalled, false);
});

test('7. Runs compensating deleteUser rollback when student_accounts linking fails', async () => {
  const { deps, deletedUsers } = makeDeps({
    ensureStudentProfileAndLink: async () => ({
      ok: false,
      isConflict: true,
      errorMessage: 'duplicate key value violates unique constraint uq_student_accounts_respondent_id',
    }),
  });
  const res = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 409);
  assert.deepEqual(deletedUsers, [CREATED_STUDENT_ID]);
});

test('8. Provisions valid student with SMTP enabled (201) without exposing password or setup_link', async () => {
  let inviteSent = false;
  const { deps, deletedUsers } = makeDeps({
    sendInviteEmail: async () => {
      inviteSent = true;
      return { sent: true };
    },
  });
  const res = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'Adit@Global.AC.ID' },
    deps,
    { smtpEnabled: true, allowReturnSetupLink: false },
  );
  assert.equal(res.status, 201);
  assert.equal(inviteSent, true);
  assert.equal(deletedUsers.length, 0);
  assert.equal(res.body.user_id, CREATED_STUDENT_ID);
  assert.equal(res.body.respondent_id, VALID_RESPONDENT_ID);
  assert.equal(res.body.email, 'adit@global.ac.id');
  assert.equal('password' in res.body, false);
  assert.equal('setup_link' in res.body, false);
});

test('9. Honest message when SMTP disabled (never claims invite email was sent)', async () => {
  let inviteSent = false;
  const { deps } = makeDeps({
    sendInviteEmail: async () => {
      inviteSent = true;
      return { sent: true };
    },
  });

  const withoutLink = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: false, allowReturnSetupLink: false },
  );
  assert.equal(withoutLink.status, 201);
  assert.equal(inviteSent, false);
  assert.match(String(withoutLink.body.message), /SMTP.*belum dikonfigurasi/i);
  assert.equal('setup_link' in withoutLink.body, false);

  const withOptInLink = await handleCreateStudentAccount(
    'Bearer admin-jwt',
    { respondent_id: VALID_RESPONDENT_ID, email: 'adit@global.ac.id' },
    deps,
    { smtpEnabled: false, allowReturnSetupLink: true },
  );
  assert.equal(withOptInLink.status, 201);
  assert.ok(typeof withOptInLink.body.setup_link === 'string');
});
