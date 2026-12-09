"""X-Plm bot pay button must open https://x-plm.online/pay (site checkout)."""
from __future__ import annotations

import json
import os
import secrets
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch


class XplmBotPayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        config = {
            "session_secret": secrets.token_urlsafe(32),
            "limit_secret": secrets.token_urlsafe(32),
            "nodes": [],
            "mail_restore": {"user": "test@example.invalid"},
            "telegram_restore_token": "kpax-token",
            "telegram_xplm_token": "xplm-token",
            "brands": {
                "xplm": {"mail": {"user": "xplm@example.invalid"}},
            },
        }
        (root / "config.json").write_text(json.dumps(config), encoding="utf-8")
        env = patch.dict(
            os.environ,
            {
                "KPAX_STAGE": "1",
                "KPAX_CONFIG": str(root / "config.json"),
                "KPAX_DB": str(root / "xplm-bot.sqlite"),
                "KPAX_PORT": "8797",
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        sys.modules.pop("panel", None)
        import panel as panel_mod

        cls.panel = panel_mod
        cls.panel.init_db()

    def setUp(self) -> None:
        self.panel.TG_WAIT.clear()
        self.markups: list = []
        self.texts: list[str] = []

        def fake_reply(chat_id, text, markup=None):
            self.texts.append(text)
            self.markups.append(markup)
            return 1

        self.reply_patch = patch.object(self.panel, "telegram_reply", side_effect=fake_reply)
        self.reply_patch.start()
        self.addCleanup(self.reply_patch.stop)

    def test_pay_button_opens_site(self) -> None:
        with self.panel.brand_context("xplm"):
            self.assertEqual(self.panel.bot_pay_url(), "https://x-plm.online/pay")
            markup = self.panel.bot_pay_markup()
            self.assertEqual(
                markup["inline_keyboard"][0][0]["url"],
                "https://x-plm.online/pay",
            )
            self.panel.bot_send_pay(9001, "someone")
        urls = [
            (m or {}).get("inline_keyboard", [[{}]])[0][0].get("url")
            for m in self.markups
            if m
        ]
        self.assertIn("https://x-plm.online/pay", urls)
        self.assertTrue(any("299" in t for t in self.texts))

    def test_kpax_pay_markup_keeps_callback(self) -> None:
        with self.panel.brand_context("kpax"):
            markup = self.panel.bot_pay_markup()
        self.assertEqual(markup["inline_keyboard"][0][0].get("callback_data"), "pay")


if __name__ == "__main__":
    unittest.main()
