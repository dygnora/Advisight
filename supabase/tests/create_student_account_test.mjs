import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buildInternalStudentAuthEmail,
  handleActivateStudentAccounts,
} from '../functions/create-student-account/handler.ts';

const RESP_1 = '52826568-fbf9-454c-9735-cb780e81dccb';
const RESP_2 = '62826568-fbf9-454c-9735-cb780e81dccc';
const RESP_3 = '72826568-fbf9-454c-9735-cb780e81dccd';
const ADMIN_ID = 'ec058553-cac5-4c0d-947a-dd08dba1cf2e';

function makeDeps(overrides = {}) {
  const deletedUsers = [];
  const createdCreds = [];
  let seq = 1;

  const respondents = {
    [RESP_1]: { id: RESP_1, full_name: 'Aditiya Surya Putra', nim: '0124160148' },
    [RESP_2]: { id: RESP_2, full_name: 'Shinta Ika', nim: '1124160149' },
    [RESP_3]: { id: RESP_3, full_name: 'Budi Santoso', nim: '1124160150' },
  };

  const deps = {
    async getCallerUserId() {
      return { userId: ADMIN_ID };
    },
    async isAdminUser() {
      return true;
    },
    async findRespondentById(id) {
      return respondents[id] ?? null;
    },
    async countRespondentsWithNim() {
      return 1;
    },
    async isRespondentLinked() {
      return false;
    },
    async isLoginNimLinked() {
      return false;
    },
    async createStudentAuthUser({ internalEmail, passwordNim, fullName }) {
      createdCreds.push({ internalEmail, passwordNim, fullName });
      return { userId: `stu-uid-${seq++}` };
    },
    async ensureStudentProfileAndLink() {
      return { ok: true };
    },
    async deleteAuthUser(userId) {
      deletedUsers.push(userId);
    },
    ...overrides,
  };

  return { deps, deletedUsers, createdCreds };
}

test('1. Single respondent activation uses exact NIM (with leading zero) as password and returns 201', async () => {
  const { deps, createdCreds } = makeDeps();
  const res = await handleActivateStudentAccounts(
    'Bearer admin-jwt',
    { respondent_id: RESP_1 },
    deps,
  );
  assert.equal(res.status, 201);
  assert.equal(res.body.login_nim, '0124160148');
  assert.equal(res.body.activated_count, 1);
  assert.equal(createdCreds[0].passwordNim, '0124160148');
  assert.equal(createdCreds[0].internalEmail, buildInternalStudentAuthEmail(RESP_1));
  assert.equal('password' in res.body, false);
});

test('2. Bulk activation activates valid students while isolating missing/linked/duplicate NIM items', async () => {
  const missingId = '99999999-9999-4999-8999-999999999999';
  const { deps, createdCreds } = makeDeps({
    isRespondentLinked: async (id) => id === RESP_2,
    countRespondentsWithNim: async (nim) => (nim === '1124160150' ? 2 : 1),
  });

  const res = await handleActivateStudentAccounts(
    'Bearer admin-jwt',
    { respondent_ids: [RESP_1, RESP_2, RESP_3, missingId, RESP_1] },
    deps,
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.total_requested, 4);
  assert.equal(res.body.activated_count, 1);
  assert.equal(res.body.already_linked_count, 1);
  assert.equal(res.body.failed_count, 2);
  assert.equal(createdCreds.length, 1);

  const statuses = Object.fromEntries(
    res.body.results.map((r) => [r.respondent_id, r.status]),
  );
  assert.equal(statuses[RESP_1], 'ACTIVATED');
  assert.equal(statuses[RESP_2], 'ALREADY_LINKED');
  assert.equal(statuses[RESP_3], 'DUPLICATE_NIM');
  assert.equal(statuses[missingId], 'NOT_FOUND');
});

test('3. Concurrent linking failure runs compensating deleteUser without stopping remaining batch items', async () => {
  const { deps, deletedUsers } = makeDeps({
    ensureStudentProfileAndLink: async ({ respondentId }) => {
      if (respondentId === RESP_1) {
        return { ok: false, isConflict: true, errorMessage: '23505 unique_violation' };
      }
      return { ok: true };
    },
  });

  const res = await handleActivateStudentAccounts(
    'Bearer admin-jwt',
    { respondent_ids: [RESP_1, RESP_2] },
    deps,
  );
  assert.equal(res.status, 200);
  assert.deepEqual(deletedUsers, ['stu-uid-1']);
  assert.equal(res.body.activated_count, 1);
  assert.equal(res.body.already_linked_count, 1);
});

test('4. Rejects invalid JWT (401) and non-Admin caller (403)', async () => {
  const { deps: unauthDeps } = makeDeps({
    getCallerUserId: async () => ({ userId: null }),
  });
  const r401 = await handleActivateStudentAccounts(
    'Bearer bad',
    { respondent_ids: [RESP_1] },
    unauthDeps,
  );
  assert.equal(r401.status, 401);

  const { deps: nonAdminDeps } = makeDeps({ isAdminUser: async () => false });
  const r403 = await handleActivateStudentAccounts(
    'Bearer pa-jwt',
    { respondent_ids: [RESP_1] },
    nonAdminDeps,
  );
  assert.equal(r403.status, 403);
});

test('5. Invalid NIM format or Auth API failure fails safely for that student only', async () => {
  const { deps, deletedUsers } = makeDeps({
    findRespondentById: async (id) => {
      if (id === RESP_1) {
        return { id: RESP_1, full_name: 'Bad NIM', nim: '12' };
      }
      if (id === RESP_2) {
        return { id: RESP_2, full_name: 'Shinta Ika', nim: '1124160149' };
      }
      return null;
    },
    createStudentAuthUser: async () => ({ errorMessage: 'Auth rate limited' }),
  });

  const res = await handleActivateStudentAccounts(
    'Bearer admin-jwt',
    { respondent_ids: [RESP_1, RESP_2] },
    deps,
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.failed_count, 2);
  assert.equal(res.body.results[0].status, 'INVALID_NIM');
  assert.equal(res.body.results[1].status, 'FAILED');
  assert.equal(deletedUsers.length, 0);
});
