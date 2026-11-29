#!/usr/bin/env python3
import unittest

import ops_metrics as m


class OpsMetricsTests(unittest.TestCase):
    def setUp(self):
        m.reset_for_tests()

    def test_allowlist_and_incr(self):
        m.incr("softprobe_ok", node="pl")
        m.incr("softprobe_ok", node="pl")
        snap = m.snapshot()
        self.assertEqual(snap["softprobe_ok|node=pl"], 2)
        with self.assertRaises(ValueError):
            m.incr("user_browsing_url")

    def test_redacts_secrets_and_urls(self):
        self.assertEqual(m.redact_label("pl"), "pl")
        self.assertEqual(
            m.redact_label("123e4567-e89b-12d3-a456-426614174000"),
            "redacted",
        )
        self.assertEqual(m.redact_label("https://evil.example/x"), "redacted")
        self.assertEqual(m.redact_label("token=abc"), "redacted")
        m.incr("connect_fail", node="https://leak.example")
        self.assertIn("connect_fail|node=redacted", m.snapshot())

    def test_otlp_opt_in_only(self):
        self.assertFalse(m.otlp_configured(None))
        self.assertFalse(m.otlp_configured(""))
        self.assertFalse(m.otlp_configured("http://insecure.example"))
        self.assertTrue(m.otlp_configured("https://otel.example/v1/metrics"))

    def test_prometheus_text_exporter(self):
        m.incr("payment_granted", node="panel")
        m.incr("wrappers_install_ok", node="pl")
        text = m.prometheus_text()
        self.assertIn("kpax_ops_counter", text)
        self.assertIn('name="payment_granted"', text)
        self.assertIn('name="wrappers_install_ok"', text)
        self.assertNotIn("http://", text)


if __name__ == "__main__":
    unittest.main()
