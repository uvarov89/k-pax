import sqlite3
import unittest
import app_login_security as auth

class LoginProofTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.db.row_factory = sqlite3.Row
        self.db.execute("""CREATE TABLE app_login(token TEXT PRIMARY KEY,user_id INT,brand TEXT,
             created_at INT,ready_at INT DEFAULT 0,consumed_at INT DEFAULT 0,code_hash TEXT DEFAULT '')""")
        self.db.commit()
        auth.migrate(self.db, 1000)
        self.db.commit()

    def tearDown(self):
        self.db.close()

    def test_email_proof_is_independent_and_brand_bound(self):
        session, proof = auth.issue(self.db, "kpax", 1, "hash", 1000)
        self.assertNotEqual(session, proof)
        self.assertIsNone(auth.email_session(self.db, "kpax", session, 1001))
        self.assertIsNone(auth.email_session(self.db, "xplm", proof, 1001))
        self.assertEqual(auth.email_session(self.db, "kpax", proof, 1001), session)
        self.assertIsNone(auth.email_session(self.db, "kpax", proof, 1600))
        self.db.execute("UPDATE app_login SET consumed_at=1002 WHERE token=?", (session,))
        self.assertIsNone(auth.email_session(self.db, "kpax", proof, 1003))

    def test_attempt_cap(self):
        session, _ = auth.issue(self.db, "kpax", 1, "correct", 1000)
        for _ in range(auth.SESSION_ATTEMPTS):
            self.assertEqual(auth.verify_code(self.db, "kpax", session, "wrong", 1001), "invalid")
        self.assertEqual(auth.verify_code(self.db, "kpax", session, "correct", 1002), "limited")
        self.assertEqual(auth.verify_code(self.db, "xplm", session, "correct", 1002), "expired")

    def test_account_cap_survives_new_sessions(self):
        for _ in range(3):
            session, _ = auth.issue(self.db, "kpax", 1, "correct", 1000)
            for _ in range(5):
                self.assertEqual(auth.verify_code(self.db, "kpax", session, "wrong", 1001), "invalid")
        session, _ = auth.issue(self.db, "kpax", 1, "correct", 1001)
        self.assertEqual(auth.verify_code(self.db, "kpax", session, "correct", 1002), "limited")

    def test_issuance_cap_and_legacy_telegram(self):
        for _ in range(auth.ISSUE_LIMIT):
            session, proof = auth.issue(self.db, "kpax", 1, "", 1000)
            self.assertEqual(proof, "")
            self.assertEqual(auth.verify_code(self.db, "kpax", session, "correct", 1001), "invalid")
        with self.assertRaises(auth.LoginRateLimited):
            auth.issue(self.db, "kpax", 1, "", 1001)
        auth.issue(self.db, "xplm", 1, "", 1001)
        auth.issue(self.db, "kpax", 1, "", 1901)

    def test_valid_code_and_expiry(self):
        session, _ = auth.issue(self.db, "kpax", 1, "correct", 1000)
        self.assertEqual(auth.verify_code(self.db, "kpax", session, "correct", 1001), "ok")
        self.assertEqual(auth.verify_code(self.db, "kpax", session, "correct", 1600), "expired")

    def test_migration_invalidates_old_pending_once(self):
        db = sqlite3.connect(":memory:")
        db.execute("CREATE TABLE app_login(token TEXT, brand TEXT, user_id INT, created_at INT, consumed_at INT, code_hash TEXT)")
        db.execute("INSERT INTO app_login VALUES('old','kpax',1,1000,0,'hash')")
        auth.migrate(db, 1001)
        self.assertEqual(db.execute("SELECT consumed_at FROM app_login").fetchone()[0], 1001)
        auth.migrate(db, 1002)
        self.assertEqual(db.execute("SELECT consumed_at FROM app_login").fetchone()[0], 1001)
        db.close()

    def test_ip_issue_cap(self):
        ip = auth.hash_ip("203.0.113.9")
        for i in range(auth.IP_ISSUE_LIMIT):
            auth.issue(self.db, "kpax", 100 + i, "hash", 1000, ip_hash=ip)
        with self.assertRaises(auth.LoginRateLimited):
            auth.issue(self.db, "kpax", 999, "hash", 1001, ip_hash=ip)
        # Other IP still allowed.
        auth.issue(self.db, "kpax", 1000, "hash", 1001, ip_hash=auth.hash_ip("198.51.100.1"))

    def test_ip_attempt_cap(self):
        ip = auth.hash_ip("203.0.113.10")
        # Spread wrong guesses across sessions so session/account caps don't trip first.
        for i in range(8):
            session, _ = auth.issue(
                self.db, "kpax", 50 + i, "correct", 1000, ip_hash=auth.hash_ip("198.51.100.2")
            )
            for _ in range(5):
                self.assertEqual(
                    auth.verify_code(
                        self.db, "kpax", session, "wrong", 1001, ip_hash=ip
                    ),
                    "invalid",
                )
        session, _ = auth.issue(
            self.db, "kpax", 200, "correct", 1001, ip_hash=auth.hash_ip("198.51.100.3")
        )
        self.assertEqual(
            auth.verify_code(self.db, "kpax", session, "correct", 1002, ip_hash=ip),
            "limited",
        )

if __name__ == "__main__":
    unittest.main()
