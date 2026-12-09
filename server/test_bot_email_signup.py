"""Bot email signup mirrors site: create_user → mail code → activate_user."""
import json
import os
import secrets
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch


class BotEmailSignupTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        config = {
            "session_secret": secrets.token_urlsafe(32),
            "limit_secret": secrets.token_urlsafe(32),
            "nodes": [],
            "mail_restore": {"user": "test@example.invalid"},
            "telegram_restore_token": "test-token",
            "brands": {
                "kpax": {"mail": {"user": "test@example.invalid"}},
            },
        }
        (root / "config.json").write_text(json.dumps(config))
        env = patch.dict(
            os.environ,
            {
                "KPAX_STAGE": "1",
                "KPAX_CONFIG": str(root / "config.json"),
                "KPAX_DB": str(root / "bot-signup.sqlite"),
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        import panel

        cls.panel = panel
        assert panel.STAGE
        panel.init_db()
        panel.TG_WAIT.clear()
        panel.STAGE_MAIL.clear()

    def setUp(self):
        self.panel.TG_WAIT.clear()
        self.panel.STAGE_MAIL.clear()
        self.replies: list[str] = []

        def fake_reply(chat_id, text, markup=None):
            self.replies.append(text)
            return 1000 + len(self.replies)

        self.reply_patch = patch.object(self.panel, "telegram_reply", side_effect=fake_reply)
        self.delete_patch = patch.object(self.panel, "telegram_delete")
        self.reply_patch.start()
        self.delete_patch.start()
        self.addCleanup(self.reply_patch.stop)
        self.addCleanup(self.delete_patch.stop)

    def test_signup_email_then_code_activates(self):
        chat_id = 424242
        email = "botuser_%s@example.invalid" % secrets.token_hex(4)
        sender = {"id": 1, "username": "bottester", "is_bot": False}

        self.panel.handle_telegram_update(
            {
                "message": {
                    "message_id": 1,
                    "chat": {"id": chat_id, "type": "private"},
                    "from": sender,
                    "text": self.panel.BTN_SIGNUP,
                }
            }
        )
        key = self.panel.tg_wait_key(chat_id)
        self.assertEqual(self.panel.TG_WAIT[key]["kind"], "signup_email")
        self.assertTrue(any("почт" in t.lower() for t in self.replies))

        self.panel.handle_telegram_update(
            {
                "message": {
                    "message_id": 2,
                    "chat": {"id": chat_id, "type": "private"},
                    "from": sender,
                    "text": email,
                }
            }
        )
        self.assertEqual(self.panel.TG_WAIT[key]["kind"], "signup_code")
        token = self.panel.TG_WAIT[key]["token"]
        self.assertTrue(token)
        self.assertTrue(self.panel.STAGE_MAIL, "verify mail should be captured in STAGE")
        user = self.panel.user_by_verify_token(token)
        self.assertIsNotNone(user)
        self.assertEqual(int(user["telegram_chat_id"] or 0), chat_id)
        self.assertEqual(0, int(user["verified"] or 0))

        # Recover plaintext code from STAGE_MAIL body.
        body = self.panel.STAGE_MAIL[-1][2]
        code = ""
        for part in body.split():
            digits = "".join(ch for ch in part if ch.isdigit())
            if len(digits) >= 4:
                code = digits
                break
        self.assertTrue(code, body)

        self.panel.handle_telegram_update(
            {
                "message": {
                    "message_id": 3,
                    "chat": {"id": chat_id, "type": "private"},
                    "from": sender,
                    "text": code,
                }
            }
        )
        self.assertNotIn(key, self.panel.TG_WAIT)
        linked = self.panel.user_by_telegram_chat(chat_id)
        self.assertIsNotNone(linked)
        self.assertEqual(1, int(linked["verified"] or 0))
        self.assertEqual(1, int(linked["active"] or 0))
        self.assertTrue(any("Ссылка доступа" in t for t in self.replies))

    def test_register_command_starts_flow(self):
        chat_id = 515151
        self.panel.handle_telegram_update(
            {
                "message": {
                    "message_id": 10,
                    "chat": {"id": chat_id, "type": "private"},
                    "from": {"id": 2, "username": "cmduser", "is_bot": False},
                    "text": "/register",
                }
            }
        )
        self.assertEqual(self.panel.TG_WAIT[self.panel.tg_wait_key(chat_id)]["kind"], "signup_email")


if __name__ == "__main__":
    unittest.main()
