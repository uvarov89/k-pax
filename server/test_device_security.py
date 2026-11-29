#!/usr/bin/env python3
import unittest

import device_security as dev


class DeviceSecurityTests(unittest.TestCase):
    def test_token_shape(self):
        self.assertFalse(dev.token_shape_ok(""))
        self.assertFalse(dev.token_shape_ok("short"))
        self.assertFalse(dev.token_shape_ok("abcdefghijklmnop/../x"))
        self.assertTrue(dev.token_shape_ok("abcdefghijklmnop"))

    def test_device_id_shape(self):
        self.assertFalse(dev.device_id_ok(""))
        self.assertFalse(dev.device_id_ok("a/b"))
        self.assertFalse(dev.device_id_ok("a\\b"))
        self.assertFalse(dev.device_id_ok("x" * 129))
        self.assertTrue(dev.device_id_ok("203.0.113.10"))

    def test_register_refuses_revoked_and_limit(self):
        slots, err = dev.register_device_slot(
            {}, device_id="d1", limit=1, kicked={"d1"}, now=1.0
        )
        self.assertEqual(err, "revoked")
        self.assertEqual(slots, {})

        slots, err = dev.register_device_slot(
            {}, device_id="d1", limit=1, kicked=set(), now=1.0
        )
        self.assertIsNone(err)
        slots, err = dev.register_device_slot(
            slots, device_id="d2", limit=1, kicked=set(), now=2.0
        )
        self.assertEqual(err, "limit")

    def test_revoke_then_reregister_blocked(self):
        slots, err = dev.register_device_slot(
            {}, device_id="d1", limit=2, kicked=set(), now=1.0
        )
        self.assertIsNone(err)
        slots, kicked, err = dev.revoke_device(slots, set(), "d1")
        self.assertIsNone(err)
        self.assertTrue(dev.is_device_revoked(kicked, "d1"))
        slots, err = dev.register_device_slot(
            slots, device_id="d1", limit=2, kicked=kicked, now=3.0
        )
        self.assertEqual(err, "revoked")


if __name__ == "__main__":
    unittest.main()
