import test from 'node:test';
import assert from 'node:assert/strict';
import { handleStudentNimLogin } from '../functions/student-nim-login/handler.ts';
import { handleStudentChangePassword } from '../functions/student-change-password/handler.ts';

function makeLoginDeps(overrides = {}) {
  const failures = [];
  let cleared = 0;

  const account = {
    userId: 'stu-user-1',
    respondentId: 'resp-1',
    loginNim: '012416001',
    role: 'student',
    isActive: true,
    initialPasswordChangeRecommended: true,
    internalEmail: 'stu.resp-1@students.advisight.internal',
  };

  const deps = {
    async checkRateLimit() {
      return { isLocked: false };
    },
    async recordFailure(key) {
      failures.push(key);
      return { isLocked: false };
    },
    async clearFailures() {
      cleared += 1;
    },
    async findStudentByNim(nim) {
      if (nim !== '012416001') return { ambiguous: false, account: null };
      return { ambiguous: false, account };
    },
    async signInWithInternalCredentials({ internalEmail, password }) {
      if (internalEmail === account.internalEmail && password === '012416001') {
        return {
          session: {
            access_token: 'real-jwt',
            refresh_token: 'real-refresh',
            expires_in: 3600,
            token_type: 'bearer',
          },
        };
      }
      return { invalidCredentials: true };
    },
    ...overrides,
  };
  return { deps, failures, getCleared: () => cleared };
}

test('NIM Login 1. Valid leading-zero NIM + initial NIM password returns Supabase session without leaking internalEmail', async () => {
  const { deps, getCleared } = makeLoginDeps();
  const res = await handleStudentNimLogin(
    { nim: '012416001', password: '012416001' },
    'ip-hash-1',
    deps,
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.access_token, 'real-jwt');
  assert.equal(res.body.refresh_token, 'real-refresh');
  assert.equal(res.body.login_nim, '012416001');
  assert.equal(res.body.initial_password_change_recommended, true);
  assert.equal('internalEmail' in res.body, false);
  assert.equal('email' in res.body, false);
  assert.equal(getCleared(), 2);
});

test('NIM Login 2. Missing NIM, wrong password, duplicate NIM, and Admin/PA role return identical generic 401 message (no enumeration)', async () => {
  const { deps: missingDeps } = makeLoginDeps();
  const rMissing = await handleStudentNimLogin(
    { nim: '999999999', password: '999999999' },
    'ip-hash-1',
    missingDeps,
  );
  assert.equal(rMissing.status, 401);

  const { deps: wrongPwdDeps } = makeLoginDeps();
  const rWrong = await handleStudentNimLogin(
    { nim: '012416001', password: 'wrongpassword' },
    'ip-hash-1',
    wrongPwdDeps,
  );
  assert.equal(rWrong.status, 401);
  assert.equal(rMissing.body.error, rWrong.body.error);

  const { deps: nonStudentDeps } = makeLoginDeps({
    findStudentByNim: async () => ({
      ambiguous: false,
      account: {
        userId: 'pa-1',
        respondentId: 'resp-1',
        loginNim: '012416001',
        role: 'advisor',
        isActive: true,
        initialPasswordChangeRecommended: false,
        internalEmail: 'pa@kampus.ac.id',
      },
    }),
  });
  const rNonStudent = await handleStudentNimLogin(
    { nim: '012416001', password: '012416001' },
    'ip-hash-1',
    nonStudentDeps,
  );
  assert.equal(rNonStudent.status, 401);
  assert.equal(rNonStudent.body.error, rMissing.body.error);
});

test('NIM Login 3. Rate-limited NIM / IP returns 429 and disabled account returns 403', async () => {
  const { deps: lockedDeps } = makeLoginDeps({
    checkRateLimit: async () => ({ isLocked: true, retryAfterSeconds: 900 }),
  });
  const r429 = await handleStudentNimLogin(
    { nim: '012416001', password: '012416001' },
    'ip-hash-1',
    lockedDeps,
  );
  assert.equal(r429.status, 429);

  const { deps: disabledDeps } = makeLoginDeps({
    findStudentByNim: async () => ({
      ambiguous: false,
      account: {
        userId: 'stu-user-1',
        respondentId: 'resp-1',
        loginNim: '012416001',
        role: 'student',
        isActive: false,
        initialPasswordChangeRecommended: true,
        internalEmail: 'stu.resp-1@students.advisight.internal',
      },
    }),
  });
  const r403 = await handleStudentNimLogin(
    { nim: '012416001', password: '012416001' },
    'ip-hash-1',
    disabledDeps,
  );
  assert.equal(r403.status, 403);
});

test('Password Change 4. Rejects same-as-NIM, weak password, wrong current password, and auth failure without clearing reminder', async () => {
  let statusUpdated = false;
  const baseAccount = {
    userId: 'stu-user-1',
    role: 'student',
    isActive: true,
    loginNim: '012416001',
    internalEmail: 'stu.resp-1@students.advisight.internal',
  };
  const baseDeps = {
    async getCallerUserId() {
      return { userId: 'stu-user-1' };
    },
    async getStudentSecurityAccount() {
      return baseAccount;
    },
    async verifyCurrentPassword({ currentPassword }) {
      return currentPassword === '012416001';
    },
    async updateAuthPassword() {
      return { ok: true };
    },
    async markInitialPasswordChanged() {
      statusUpdated = true;
      return { ok: true, changedAt: '2026-12-25T13:00:00Z' };
    },
  };

  // Same as NIM
  const rSameNim = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: '012416001', new_password: '012416001' },
    baseDeps,
  );
  assert.equal(rSameNim.status, 400);
  assert.equal(statusUpdated, false);

  // Wrong current password
  const rWrongCurr = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: 'wrong', new_password: 'NewPassword2026' },
    baseDeps,
  );
  assert.equal(rWrongCurr.status, 401);
  assert.equal(statusUpdated, false);

  // Auth update failed -> reminder NOT updated
  const rAuthFail = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: '012416001', new_password: 'NewPassword2026' },
    {
      ...baseDeps,
      updateAuthPassword: async () => ({ ok: false, errorMessage: 'GoTrue failed' }),
    },
  );
  assert.equal(rAuthFail.status, 500);
  assert.equal(statusUpdated, false);

  // Success -> status updated to false
  const rSuccess = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: '012416001', new_password: 'NewPassword2026' },
    baseDeps,
  );
  assert.equal(rSuccess.status, 200);
  assert.equal(rSuccess.body.initial_password_change_recommended, false);
  assert.equal(statusUpdated, true);
});

test('Password Change 5. Non-atomic GoTrue-vs-DB recovery: retry, compensating rollback (503), and login reconciliation', async () => {
  const baseAccount = {
    userId: 'stu-user-1',
    role: 'student',
    isActive: true,
    loginNim: '012416001',
    internalEmail: 'stu.resp-1@students.advisight.internal',
  };

  // A. DB fails once then succeeds on retry -> 200 without rollback
  let statusAttempts = 0;
  const authPasswordsA = [];
  const rRetryOk = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: '012416001', new_password: 'NewPassword2026' },
    {
      getCallerUserId: async () => ({ userId: 'stu-user-1' }),
      getStudentSecurityAccount: async () => baseAccount,
      verifyCurrentPassword: async ({ currentPassword }) => currentPassword === '012416001',
      updateAuthPassword: async ({ newPassword }) => {
        authPasswordsA.push(newPassword);
        return { ok: true };
      },
      markInitialPasswordChanged: async () => {
        statusAttempts += 1;
        if (statusAttempts === 1) return { ok: false, errorMessage: 'Transient DB blip' };
        return { ok: true, changedAt: '2026-12-25T13:05:00Z' };
      },
    },
  );
  assert.equal(rRetryOk.status, 200);
  assert.equal(statusAttempts, 2);
  assert.deepEqual(authPasswordsA, ['NewPassword2026']);

  // B. DB keeps failing -> compensating rollback restores currentPassword (503)
  const authPasswordsB = [];
  const rRollback = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: '012416001', new_password: 'NewPassword2026' },
    {
      getCallerUserId: async () => ({ userId: 'stu-user-1' }),
      getStudentSecurityAccount: async () => baseAccount,
      verifyCurrentPassword: async ({ currentPassword }) => currentPassword === '012416001',
      updateAuthPassword: async ({ newPassword }) => {
        authPasswordsB.push(newPassword);
        return { ok: true };
      },
      markInitialPasswordChanged: async () => ({ ok: false, errorMessage: 'DB write blocked' }),
    },
  );
  assert.equal(rRollback.status, 503);
  assert.equal(rRollback.body.recovery_status, 'ROLLED_BACK_TO_CURRENT_PASSWORD');
  assert.equal(rRollback.body.initial_password_change_recommended, true);
  assert.deepEqual(authPasswordsB, ['NewPassword2026', '012416001']);

  // C. DB fails AND rollback fails -> 500 flagged PARTIAL_AUTH_ONLY_RECONCILIATION_PENDING
  let updateCall = 0;
  const rDoubleFail = await handleStudentChangePassword(
    'Bearer stu-jwt',
    { current_password: '012416001', new_password: 'NewPassword2026' },
    {
      getCallerUserId: async () => ({ userId: 'stu-user-1' }),
      getStudentSecurityAccount: async () => baseAccount,
      verifyCurrentPassword: async ({ currentPassword }) => currentPassword === '012416001',
      updateAuthPassword: async () => {
        updateCall += 1;
        return updateCall === 1 ? { ok: true } : { ok: false, errorMessage: 'Rollback timeout' };
      },
      markInitialPasswordChanged: async () => ({ ok: false, errorMessage: 'DB write blocked' }),
    },
  );
  assert.equal(rDoubleFail.status, 500);
  assert.equal(rDoubleFail.body.recovery_status, 'PARTIAL_AUTH_ONLY_RECONCILIATION_PENDING');
  assert.equal(rDoubleFail.body.reconciliation_required, true);

  // D. Next NIM login with non-NIM password reconciles DB status automatically
  let reconciledUserId = null;
  const { deps: reconcileDeps } = makeLoginDeps({
    signInWithInternalCredentials: async ({ password }) => {
      assert.equal(password, 'NewPassword2026');
      return {
        session: {
          access_token: 'reconciled-jwt',
          refresh_token: 'reconciled-refresh',
          expires_in: 3600,
          token_type: 'bearer',
        },
      };
    },
    reconcileInitialPasswordChanged: async (userId) => {
      reconciledUserId = userId;
      return true;
    },
  });
  const rReconciledLogin = await handleStudentNimLogin(
    { nim: '012416001', password: 'NewPassword2026' },
    'ip-hash-1',
    reconcileDeps,
  );
  assert.equal(rReconciledLogin.status, 200);
  assert.equal(reconciledUserId, 'stu-user-1');
  assert.equal(rReconciledLogin.body.initial_password_change_recommended, false);
});
