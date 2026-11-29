#!/usr/bin/env python3
from __future__ import annotations

import unittest

import ops_metrics
import otel_bridge


class OtelBridgeTests(unittest.TestCase):
    def setUp(self) -> None:
        ops_metrics.reset_for_tests()

    def test_prometheus_text(self) -> None:
        ops_metrics.incr("softprobe_ok", node="panel")
        text = otel_bridge.render_prometheus()
        self.assertIn("kpax_ops_counter", text)
        self.assertIn('name="softprobe_ok"', text)
        self.assertNotIn("http://", text)

    def test_otlp_default_off(self) -> None:
        self.assertFalse(otel_bridge.otlp_enabled())


if __name__ == "__main__":
    unittest.main()
