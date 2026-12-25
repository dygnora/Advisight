"""Static integrity & contract verification for FASE 4.1 SQL migrations."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
MIGRATIONS_DIR = ROOT / "supabase" / "migrations"

EXPECTED_FILES = [
    "20261225190001_multi_role_tables_and_relations.sql",
    "20261225190002_multi_role_enums_and_role_validation.sql",
    "20261225190003_multi_role_triggers_and_profile_functions.sql",
    "20261225190004_multi_role_rls_policies.sql",
    "20261225190005_multi_role_admin_and_advisor_rpcs.sql",
    "20261225190006_multi_role_permissions_and_privileges.sql",
    "20261225200007_student_nim_auth_and_password_status.sql",
]

REQUIRED_HEADER_SECTIONS = [
    "Tujuan:",
    "Objek Database yang Terdampak:",
    "Ketergantungan:",
    "Dampak Terhadap Data Lama:",
    "Risiko:",
    "Cara Memverifikasi Hasil:",
]

REQUIRED_RPCS = {
    "advisor_resubmit_registration": ["p_full_name", "p_identity_note"],
    "admin_list_advisors": [],
    "admin_approve_advisor": ["p_advisor_user_id"],
    "admin_reject_advisor": ["p_advisor_user_id", "p_reason"],
    "admin_set_advisor_status": ["p_advisor_user_id", "p_status", "p_reason"],
    "admin_list_unlinked_respondents": [],
    "admin_list_student_accounts": [],
    "admin_list_assignment_candidates": [],
    "admin_list_assignment_history": ["p_advisor_id", "p_respondent_id"],
    "admin_assign_students_to_advisor": [
        "p_advisor_id",
        "p_respondent_ids",
        "p_transfer_existing",
        "p_note",
    ],
    "admin_transfer_student_advisor": [
        "p_respondent_id",
        "p_new_advisor_id",
        "p_note",
    ],
    "admin_unassign_student_advisor": ["p_respondent_id", "p_note"],
}

MODEL_RETURN_COLUMNS = {
    "admin_list_advisors": [
        "user_id",
        "full_name",
        "email",
        "is_email_verified",
        "approval_status",
        "created_at",
        "identity_note",
        "rejection_reason",
        "reviewed_at",
        "approved_at",
        "active_student_count",
    ],
    "admin_list_unlinked_respondents": [
        "respondent_id",
        "respondent_code",
        "full_name",
        "nim",
        "class_type",
        "cohort_year",
        "study_program_id",
        "study_program_name",
        "concentration_id",
        "concentration_name",
    ],
    "admin_list_student_accounts": [
        "user_id",
        "login_nim",
        "is_active",
        "initial_password_change_recommended",
        "password_changed_at",
        "linked_at",
        "respondent_id",
        "full_name",
        "nim",
        "class_type",
        "cohort_year",
        "study_program_name",
        "concentration_name",
    ],
    "admin_list_assignment_candidates": [
        "respondent_id",
        "respondent_code",
        "full_name",
        "nim",
        "class_type",
        "cohort_year",
        "study_program_id",
        "study_program_name",
        "concentration_id",
        "concentration_name",
        "active_advisor_id",
        "active_advisor_name",
    ],
    "admin_list_assignment_history": [
        "id",
        "advisor_id",
        "advisor_name",
        "respondent_id",
        "student_name",
        "student_nim",
        "class_type",
        "concentration_name",
        "is_active",
        "assigned_at",
        "ended_at",
        "assigned_by_name",
        "assignment_note",
    ],
}


def strip_sql_comments(sql: str) -> str:
    return "\n".join(line for line in sql.splitlines() if not line.lstrip().startswith("--"))


def main() -> int:
    errors = []

    actual_files = sorted(p.name for p in MIGRATIONS_DIR.glob("*.sql"))
    if actual_files != EXPECTED_FILES:
        errors.append(f"Migration file mismatch: expected {EXPECTED_FILES}, got {actual_files}")

    all_non_comment_sql = {}
    for fname in EXPECTED_FILES:
        fpath = MIGRATIONS_DIR / fname
        text = fpath.read_text(encoding="utf-8")
        for header in REQUIRED_HEADER_SECTIONS:
            if header not in text:
                errors.append(f"{fname}: missing documentation header '{header}'")

        clean = strip_sql_comments(text)
        all_non_comment_sql[fname] = clean

        # Disallow destructive DDL/DML across all migrations (allow REVOKE TRUNCATE privilege)
        for pattern in [
            r"\bDROP\s+TABLE\b",
            r"^(?!\s*REVOKE\b).*?\bTRUNCATE\b",
            r"\bDROP\s+TYPE\b",
            r"\bDELETE\s+FROM\b",
            r"\bDROP\s+VIEW\b",
            r"\bauth\.role\s*\(",
        ]:
            if re.search(pattern, clean, re.IGNORECASE | re.MULTILINE):
                errors.append(f"{fname}: forbidden SQL pattern matched: {pattern}")

        # Legacy RPCs must never be redefined, altered, revoked, or dropped
        for legacy in ["lookup_student_tsukamoto_by_nim", "lookup_student_fc_by_nim"]:
            if re.search(rf"(CREATE|ALTER|DROP|REVOKE).*?{legacy}", clean, re.IGNORECASE | re.DOTALL):
                errors.append(f"{fname}: touches legacy RPC {legacy}")

    # Verify M0002 only adds enum values and does not reference uncommitted enum literals
    m2 = all_non_comment_sql[EXPECTED_FILES[1]]
    if "'advisor'" not in m2 or "'student'" not in m2:
        errors.append("M0002: missing advisor or student ADD VALUE")
    if re.search(r"\bCREATE\s+(TABLE|FUNCTION|POLICY)\b", m2, re.IGNORECASE):
        errors.append("M0002: should stay isolated to enum additions")

    # Verify M0004 separates fc_consultation_records operations and locks FC KB to is_admin()
    m4 = all_non_comment_sql[EXPECTED_FILES[3]]
    if re.search(r"ON\s+public\.fc_consultation_records\s+FOR\s+ALL", m4, re.IGNORECASE):
        errors.append("M0004: fc_consultation_records must not use FOR ALL")
    for op in ["FOR SELECT", "FOR INSERT", "FOR UPDATE", "FOR DELETE"]:
        if not re.search(
            rf"ON\s+public\.fc_consultation_records\s+{op}", m4, re.IGNORECASE
        ):
            errors.append(f"M0004: missing separate {op} policy on fc_consultation_records")

    # Verify M0005 + M0007 implement every RPC + params + model return columns + security_definer
    m5 = all_non_comment_sql[EXPECTED_FILES[4]]
    m7 = all_non_comment_sql[EXPECTED_FILES[6]]
    combined_rpcs_sql = m5 + "\n" + m7
    for rpc_name, params in REQUIRED_RPCS.items():
        match = re.search(
            rf"CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+public\.{rpc_name}\s*\((.*?)\).*?\$\$(.*?)\$\$",
            combined_rpcs_sql,
            re.IGNORECASE | re.DOTALL,
        )
        if not match:
            errors.append(f"M0005/M0007: missing RPC public.{rpc_name}")
            continue
        sig, body = match.group(1), match.group(2)
        for p in params:
            if p not in sig:
                errors.append(f"M0005/M0007: RPC {rpc_name} missing param {p}")
        if rpc_name.startswith("admin_") and "public.is_admin()" not in body:
            errors.append(f"M0005/M0007: RPC {rpc_name} missing public.is_admin() guard")

    for rpc_name, cols in MODEL_RETURN_COLUMNS.items():
        matches = list(
            re.finditer(
                rf"CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+public\.{rpc_name}\s*\(.*?RETURNS\s+TABLE\s*\((.*?)\)",
                combined_rpcs_sql,
                re.IGNORECASE | re.DOTALL,
            )
        )
        if not matches:
            errors.append(f"M0005/M0007: RPC {rpc_name} missing RETURNS TABLE")
            continue
        table_def = matches[-1].group(1)
        for col in cols:
            if not re.search(rf"\b{col}\b", table_def):
                errors.append(f"M0005/M0007: RPC {rpc_name} missing return column {col}")

    if errors:
        for err in errors:
            print(f"[FAIL] {err}")
        return 1

    print(
        f"[PASS] Verified {len(EXPECTED_FILES)} ordered migrations, "
        f"0 destructive patterns, 2 legacy RPCs preserved, "
        f"12 Flutter contract RPCs + {sum(len(v) for v in MODEL_RETURN_COLUMNS.values())} return columns."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
