#!/usr/bin/env python3
import unittest

import subscription_tiers as st


class SubscriptionTierTests(unittest.TestCase):
    def test_defaults_personal(self):
        self.assertEqual(st.tier_for(None).id, "personal")
        self.assertEqual(st.device_limit_for(""), 3)
        self.assertFalse(st.allows_seat_invite("personal"))

    def test_family_and_business(self):
        self.assertTrue(st.allows_seat_invite("family"))
        self.assertEqual(st.device_limit_for("family"), 6)
        self.assertTrue(st.allows_seat_invite("business"))
        self.assertEqual(st.device_limit_for("business"), 25)

    def test_unknown_falls_back(self):
        self.assertEqual(st.tier_for("enterprise-unknown").id, "personal")

    def test_feature_flag_keeps_fallback(self):
        self.assertEqual(
            st.effective_device_limit("family", fallback=2, env={}),
            2,
        )
        self.assertEqual(
            st.effective_device_limit(
                "family", fallback=2, env={"KPAX_TIERS_ENABLED": "1"}
            ),
            6,
        )


if __name__ == "__main__":
    unittest.main()
