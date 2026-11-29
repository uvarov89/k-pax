"""Loopback HTTP integration tests. Synthetic accounts, temporary SQLite, stage mail only."""
import json
import os
import re
import secrets
import tempfile
import threading
import unittest
from contextlib import closing
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from unittest.mock import patch

class AppLoginHTTPTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        cls.edge = secrets.token_urlsafe(32)
        config = {"session_secret": secrets.token_urlsafe(32),
                  "limit_secret": secrets.token_urlsafe(32),
                  "nodes": [], "mail_restore": {"user": "test@example.invalid"},
                  "brands": {"xplm": {"edge_secret": cls.edge, "edge_ips": ["127.0.0.1"],
                                      "mail": {"user": "test@example.invalid"}}}}
        (root / "config.json").write_text(json.dumps(config))
        env = patch.dict(os.environ, {"KPAX_STAGE": "1", "KPAX_CONFIG": str(root / "config.json"),
                                      "KPAX_DB": str(root / "test.sqlite")})
        env.start()
        cls.addClassCleanup(env.stop)
        import panel
        cls.panel = panel
        assert panel.STAGE and Path(panel.DB_PATH) == root / "test.sqlite"
        panel.init_db()
        server = panel.ThreadingHTTPServer(("127.0.0.1", 0), panel.Handler)
        cls.server = server
        cls.base = "http://127.0.0.1:%d" % server.server_port
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        cls.addClassCleanup(thread.join, 5)
        cls.addClassCleanup(server.server_close)
        cls.addClassCleanup(server.shutdown)

    def req(self, brand, path, data=None, as_json=True):
        headers = {"Host": "k-pax.space"}
        if brand == "xplm":
            headers.update({"Host": "x-plm.online", "X-Plm-Edge": self.edge,
                            "X-Edge-Host": "x-plm.online", "X-Edge-Client": "192.0.2.2"})
        body = None
        if data is not None:
            body = json.dumps(data).encode()
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(self.base + path, data=body, headers=headers)
        try:
            response = urllib.request.urlopen(request, timeout=5)
        except urllib.error.HTTPError as exc:
            response = exc
        with response:
            raw = response.read()
            return response.status, json.loads(raw) if as_json else raw

    def account(self, brand):
        # Seed an already verified account rather than touching provisioning.
        email = secrets.token_hex(8) + "@example.invalid"
        token = secrets.token_urlsafe(24)
        now = self.panel.now_ts()
        # A six-digit account ID fragment must never be mistaken for the OTP.
        with closing(self.panel.db()) as conn, conn:
            conn.execute("""INSERT INTO users(public_id,token,contact,uuid,hy2_password,created_at,expires_at,active,verified,brand)
                          VALUES(?,?,?,?,?,?,?,1,1,?)""",
                         (("KP-" if brand == "kpax" else "XP-") + "123456ab" + secrets.token_hex(8), token, email,
                          secrets.token_hex(16), secrets.token_hex(16), now, now + 86400, brand))
        return email

    def issue(self, brand, email):
        status, body = self.req(brand, "/app/login", {"contact": email})
        self.assertEqual(status, 200)
        session = body["session"]
        mail = self.panel.STAGE_MAIL[-1][2]
        proof_match = re.search(r"/app/confirm\?t=([A-Za-z0-9_-]+)", mail)
        code_match = re.search(r"^Код для приложения: ([0-9]{6})$", mail, re.MULTILINE)
        self.assertIsNotNone(proof_match, "Stage email must contain a confirmation link")
        self.assertIsNotNone(code_match, "Stage email must contain a six-digit code")
        proof = proof_match.group(1)
        code = code_match.group(1)
        self.assertNotEqual(session, proof)
        self.assertIn("https://" + ("k-pax.space" if brand == "kpax" else "x-plm.online") + "/app/confirm", mail)
        return session, proof, code

    def poll(self, brand, session):
        return self.req(brand, "/app/login/status", {"session": session})[1]["status"]

    def test_email_link_requires_independent_proof_for_each_brand(self):
        for brand, other in (("kpax", "xplm"), ("xplm", "kpax")):
            with self.subTest(brand=brand):
                session, proof, _ = self.issue(brand, self.account(brand))
                self.req(brand, "/app/confirm?t=" + session, as_json=False)
                self.assertEqual(self.poll(brand, session), "pending")
                self.req(other, "/app/confirm?t=" + proof, as_json=False)
                self.assertEqual(self.poll(brand, session), "pending")
                self.req(brand, "/app/confirm?t=" + proof, as_json=False)
                self.assertEqual(self.poll(brand, session), "ready")
                self.assertEqual(self.poll(brand, session), "expired")

    def test_code_success_and_attempt_cap_for_each_brand(self):
        for brand in ("kpax", "xplm"):
            with self.subTest(brand=brand):
                email = self.account(brand)
                session, _, code = self.issue(brand, email)
                status, body = self.req(brand, "/app/login/code", {"session": session, "code": code})
                self.assertEqual(status, 200)
                self.assertEqual(body["status"], "ready")
                self.assertEqual(self.poll(brand, session), "expired")
                session, _, code = self.issue(brand, email)
                wrong = "000000" if code != "000000" else "111111"
                for _ in range(5):
                    status, _ = self.req(brand, "/app/login/code", {"session": session, "code": wrong})
                    self.assertEqual(status, 400)
                status, _ = self.req(brand, "/app/login/code", {"session": session, "code": code})
                self.assertEqual(status, 429)

if __name__ == "__main__":
    unittest.main()
