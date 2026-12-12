#!/usr/bin/env python3
import unittest

import payment_security as pay


class PaymentSecurityTests(unittest.TestCase):
    def test_early_grant_idempotent(self):
        self.assertEqual(pay.early_invoice_result(None), "missing")
        self.assertEqual(pay.early_invoice_result("CONFIRMED"), "duplicate")
        self.assertIsNone(pay.early_invoice_result("PENDING"))
        self.assertIsNone(pay.early_invoice_result("CREATED"))

    def test_early_chargeback_idempotent(self):
        self.assertEqual(pay.early_chargeback_result(None), "missing")
        self.assertEqual(pay.early_chargeback_result("CHARGEBACKED"), "duplicate")
        self.assertIsNone(pay.early_chargeback_result("CONFIRMED"))

    def test_tenant_shop_isolation(self):
        self.assertTrue(pay.shop_matches_invoice_brand("kpax", None))
        self.assertTrue(pay.shop_matches_invoice_brand("kpax", "kpax"))
        self.assertTrue(pay.shop_matches_invoice_brand("xplm", "xplm"))
        self.assertFalse(pay.shop_matches_invoice_brand("kpax", "xplm"))
        self.assertFalse(pay.shop_matches_invoice_brand("xplm", "kpax"))

    def test_amount_currency_gate(self):
        self.assertTrue(pay.invoice_amount_ok(299, "RUB", 299))
        self.assertFalse(pay.invoice_amount_ok(298, "RUB", 299))
        self.assertFalse(pay.invoice_amount_ok(299, "USD", 299))

    def test_claim_race_is_duplicate(self):
        self.assertFalse(pay.claim_update_means_duplicate(1))
        self.assertTrue(pay.claim_update_means_duplicate(0))
        self.assertTrue(pay.claim_update_means_duplicate(2))

    def test_double_grant_blocked(self):
        self.assertEqual(pay.grant_invoice_outcome("CONFIRMED", 1), "duplicate")
        self.assertEqual(pay.grant_invoice_outcome("PENDING", 0), "duplicate")
        self.assertIsNone(pay.grant_invoice_outcome("PENDING", 1))
        self.assertEqual(pay.grant_invoice_outcome(None, 1), "missing")

    def test_pay_redirect_allows_platega_form_hosts(self):
        self.assertTrue(pay.pay_redirect_ok("https://pay.platega.io/x?qrsbp"))
        self.assertTrue(pay.pay_redirect_ok("https://payment.platega.com/?qrsbp"))
        self.assertTrue(pay.pay_redirect_ok("https://nlx73t.platega.io/?qrsbp"))
        self.assertTrue(pay.pay_redirect_ok("https://app.payplatega.com/pay"))
        self.assertTrue(pay.pay_redirect_ok("https://foo.payplatform.cc/a"))
        self.assertFalse(pay.pay_redirect_ok("http://pay.platega.io/x"))
        self.assertFalse(pay.pay_redirect_ok("https://evil.example/pay.platega.io"))
        self.assertFalse(pay.pay_redirect_ok("https://platega.io.evil.com/x"))
        self.assertFalse(pay.pay_redirect_ok("https://notplatega.io/x"))
        self.assertFalse(pay.pay_redirect_ok("https://platega.com.evil.com/x"))

    def test_platega_buyer_email(self):
        self.assertEqual(
            pay.platega_buyer_email("User@Mail.ru", "abc"),
            "user@mail.ru",
        )
        self.assertEqual(
            pay.platega_buyer_email("@nick", "uuid-1", telegram_chat_id=5512345678),
            "5512345678@telegram.org",
        )
        self.assertEqual(
            pay.platega_buyer_email("@nick", "a1b2-c3", None),
            "a1b2c3@mail.ru",
        )


if __name__ == "__main__":
    unittest.main()
