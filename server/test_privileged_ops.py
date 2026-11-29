#!/usr/bin/env python3
import unittest

import privileged_ops as priv


class PrivilegedOpsTests(unittest.TestCase):
    def test_confirm_token(self):
        self.assertEqual(priv.extract_confirm_token("/kpax backup\nCONFIRM: BACKUP"), "BACKUP")
        self.assertIsNone(priv.extract_confirm_token("no confirm"))
        self.assertIsNone(priv.require_confirm_token("CONFIRM: BACKUP", "BACKUP"))
        self.assertEqual(priv.require_confirm_token("CONFIRM: DNS", "BACKUP"), "confirm_mismatch")
        self.assertEqual(priv.require_confirm_token("hello", "BACKUP"), "confirm_missing")

    def test_admin_gate(self):
        err = priv.admin_action_allowed(
            is_admin=True,
            confirm_body="CONFIRM: WRAPPERS",
            expected_confirm="WRAPPERS",
        )
        self.assertIsNone(err)
        self.assertEqual(
            priv.admin_action_allowed(
                is_admin=False,
                confirm_body="CONFIRM: WRAPPERS",
                expected_confirm="WRAPPERS",
            ),
            "forbidden",
        )

    def test_redact_secrets(self):
        self.assertEqual(priv.redact_secret_value("abc"), "<redacted>")
        out = priv.redact_mapping({"token": "secret-uuid-here", "node": "pl"})
        self.assertEqual(out["token"], "<redacted>")
        self.assertEqual(out["node"], "pl")


if __name__ == "__main__":
    unittest.main()