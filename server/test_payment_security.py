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


if __name__ == "__main__":
    unittest.main()
