#!/usr/bin/env python3
from __future__ import annotations

import unittest

import app_api_security as api


class AppApiSecurityTests(unittest.TestCase):
    def test_brand_from_host(self) -> None:
        self.assertEqual(
            api.brand_id_from_host(
                "x-plm.online",
                xplm_hosts={"x-plm.online"},
                kpax_hosts={"k-pax.space"},
            ),
            "xplm",
        )
        self.assertIsNone(
            api.brand_id_from_host(
                "evil.example",
                xplm_hosts={"x-plm.online"},
                kpax_hosts={"k-pax.space"},
            )
        )

    def test_cross_brand_and_token(self) -> None:
        self.assertEqual(api.refuse_cross_brand_token("kpax", "xplm"), "cross_brand")
        self.assertIsNone(api.refuse_cross_brand_token("kpax", "kpax"))
        tok, err = api.app_token_or_error("short")
        self.assertIsNone(tok)
        self.assertEqual(err, "bad_token")


if __name__ == "__main__":
    unittest.main()
