#!/usr/bin/env python3
import unittest

import device_lifecycle as life


class DeviceLifecycleTests(unittest.TestCase):
    def test_admit_and_revoke(self):
        now = 1_700_000_000.0
        slots: dict[str, dict] = {}
        kicked: set[str] = set()
        slots, err = life.admit_device(
            slots, device_id="dev-a", limit=2, kicked=kicked, now=now
        )
        self.assertIsNone(err)
        self.assertIn("dev-a", slots)
        slots, kicked, err = life.revoke_device_slot(slots, kicked, "dev-a")
        self.assertIsNone(err)
        self.assertNotIn("dev-a", slots)
        self.assertTrue(life.is_device_blocked(kicked, "dev-a"))
        slots2, err2 = life.admit_device(
            slots, device_id="dev-a", limit=2, kicked=kicked, now=now + 1
        )
        self.assertEqual(err2, "revoked")
        self.assertEqual(slots2, slots)

    def test_token_shape(self):
        self.assertFalse(life.token_admits_devices("short"))
        self.assertTrue(life.token_admits_devices("a" * 20))


if __name__ == "__main__":
    unittest.main()