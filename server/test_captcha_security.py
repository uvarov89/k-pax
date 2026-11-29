#!/usr/bin/env python3
import unittest

import captcha_security as cap


class CaptchaSecurityTests(unittest.TestCase):
    def setUp(self):
        self.secret = cap.secret_from_config({"limit_secret": "test"})

    def test_issue_and_verify(self):
        prompt, token = cap.issue(self.secret, now=1000, randbelow=lambda n: 3)
        # a=5,b=5 → 10
        self.assertIn("+", prompt)
        self.assertTrue(cap.verify(self.secret, token, "10", now=1001))
        self.assertFalse(cap.verify(self.secret, token, "11", now=1001))

    def test_expiry_and_tamper(self):
        _, token = cap.issue(self.secret, now=1000, randbelow=lambda n: 1)
        self.assertFalse(cap.verify(self.secret, token, "4", now=2000))
        bad = token[:-1] + ("0" if token[-1] != "0" else "1")
        self.assertFalse(cap.verify(self.secret, bad, "4", now=1001))

    def test_secret_derivation_stable(self):
        a = cap.secret_from_config({"limit_secret": "x"})
        b = cap.secret_from_config({"limit_secret": "x"})
        self.assertEqual(a, b)
        self.assertNotEqual(a, cap.secret_from_config({"limit_secret": "y"}))


if __name__ == "__main__":
    unittest.main()
