#!/usr/bin/env python3
import unittest

import reserve_control as rc


class ReserveControlTests(unittest.TestCase):
    def test_host_allowlist(self):
        self.assertTrue(rc.host_allowed_for_scaffold("localhost"))
        self.assertTrue(rc.host_allowed_for_scaffold("api.staging.k-pax.invalid"))
        self.assertFalse(rc.host_allowed_for_scaffold("k-pax.space"))
        self.assertFalse(rc.host_allowed_for_scaffold(""))

    def test_drill_transitions(self):
        s = rc.ReserveDrillState.idle
        s = rc.next_state(s, "stage")
        self.assertEqual(s, rc.ReserveDrillState.staging_manifest)
        s = rc.next_state(s, "canary")
        self.assertEqual(s, rc.ReserveDrillState.canary)
        s = rc.next_state(s, "complete")
        self.assertEqual(s, rc.ReserveDrillState.completed)
        self.assertEqual(
            rc.next_state(rc.ReserveDrillState.canary, "abort"),
            rc.ReserveDrillState.aborted,
        )


if __name__ == "__main__":
    unittest.main()
