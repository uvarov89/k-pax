"""Application login proof and bounded OTP attempts; no network or production side effects."""
import hashlib
import hmac
import re
import secrets

EMAIL_TTL = 600
TELEGRAM_TTL = 1800
ISSUE_WINDOW = 900
ISSUE_LIMIT = 5
SESSION_ATTEMPTS = 5
ACCOUNT_ATTEMPTS = 15

class LoginRateLimited(Exception):
    pass

def digest_proof(proof):
    return hashlib.sha256(proof.encode("ascii")).hexdigest()

def migrate(conn, now):
    cols = {row[1] for row in conn.execute("PRAGMA table_info(app_login)")}
    if "confirm_hash" not in cols:
        conn.execute("ALTER TABLE app_login ADD COLUMN confirm_hash TEXT NOT NULL DEFAULT ''")
        # Old pending sessions cannot be trusted under the new proof model.
        conn.execute("UPDATE app_login SET consumed_at=? WHERE consumed_at=0", (now,))
    if "code_attempts" not in cols:
        conn.execute("ALTER TABLE app_login ADD COLUMN code_attempts INTEGER NOT NULL DEFAULT 0")
    conn.execute("CREATE INDEX IF NOT EXISTS app_login_confirm ON app_login(brand, confirm_hash)")
    conn.execute("CREATE INDEX IF NOT EXISTS app_login_rate ON app_login(brand, user_id, created_at)")

def expired(row, now):
    ttl = EMAIL_TTL if row["code_hash"] else TELEGRAM_TTL
    return int(row["created_at"]) + ttl <= now

def issue(conn, brand, user_id, code_hash, now):
    token = secrets.token_urlsafe(24)
    proof = secrets.token_urlsafe(32) if code_hash else ""
    with conn:
        conn.execute("BEGIN IMMEDIATE")
        count = conn.execute(
            "SELECT count(*) FROM app_login WHERE brand=? AND user_id=? AND created_at>?",
            (brand, user_id, now - ISSUE_WINDOW),
        ).fetchone()[0]
        if count >= ISSUE_LIMIT:
            raise LoginRateLimited()
        conn.execute(
            """INSERT INTO app_login(token,user_id,brand,created_at,ready_at,consumed_at,code_hash,confirm_hash)
               VALUES(?,?,?,?,0,0,?,?)""",
            (token, user_id, brand, now, code_hash, digest_proof(proof) if proof else ""),
        )
    return token, proof

def verify_code(conn, brand, token, supplied_hash, now):
    # Both per-session and per-account limits persist across process restarts.
    with conn:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute("SELECT * FROM app_login WHERE token=? AND brand=?", (token, brand)).fetchone()
        if row is None or expired(row, now) or row["consumed_at"]:
            return "expired"
        if not row["code_hash"]:
            return "invalid"
        attempts = conn.execute(
            "SELECT coalesce(sum(code_attempts),0) FROM app_login WHERE brand=? AND user_id=? AND created_at>?",
            (brand, row["user_id"], now - ISSUE_WINDOW),
        ).fetchone()[0]
        if row["code_attempts"] >= SESSION_ATTEMPTS or attempts >= ACCOUNT_ATTEMPTS:
            return "limited"
        if not supplied_hash or not hmac.compare_digest(supplied_hash, row["code_hash"]):
            conn.execute("UPDATE app_login SET code_attempts=code_attempts+1 WHERE token=? AND brand=?", (token, brand))
            return "invalid"
        return "ok"

def email_session(conn, brand, proof, now):
    if not re.fullmatch(r"[A-Za-z0-9_-]{43}", proof):
        return None
    row = conn.execute(
        "SELECT * FROM app_login WHERE brand=? AND confirm_hash=? AND confirm_hash<>''",
        (brand, digest_proof(proof)),
    ).fetchone()
    if row is None or not row["code_hash"] or row["consumed_at"] or expired(row, now):
        return None
    return row["token"]
