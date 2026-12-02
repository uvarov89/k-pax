#!/usr/bin/env python3
import unittest

import wg_keys as wk


# Test vectors only — not production keys.
_SAMPLE_PRIV = "YNXtAzepDqRv9H52osJVDQnznT5AM11eCK3ESpwSt04="
_SAMPLE_PUB = "Z1XXLsKYkYxuiYjJIkRvtIKFepCYHTgON+GwPq7SOV4="


class WgKeysTests(unittest.TestCase):
    def test_generate_keypair_shape(self):
        pair = wk.generate_keypair()
        self.assertTrue(wk.wg_private_key_ok(pair.private_key))
        self.assertTrue(wk.wg_public_key_ok(pair.public_key))
        self.assertNotEqual(pair.private_key, pair.public_key)

    def test_peer_registry_stores_public_only(self):
        reg = wk.PeerRegistry()
        reg.put("peer-a", public_key=_SAMPLE_PUB, label="staging")
        self.assertEqual(reg.get("peer-a")["public_key"], _SAMPLE_PUB)

    def test_validate_amnezia_params(self):
        errs = wk.validate_amnezia_params({"jmin": 80, "jmax": 40})
        self.assertIn("jmax must be >= jmin", errs)
        ok = wk.validate_amnezia_params({"jc": 4, "jmin": 40, "jmax": 70, "h1": "12345"})
        self.assertEqual(ok, [])

    def test_peer_config_snippet_contains_keys(self):
        snippet = wk.peer_config_snippet(
            private_key=_SAMPLE_PRIV,
            local_address="10.66.66.2/32",
            peer_public_key=_SAMPLE_PUB,
            endpoint_host="wg.example.net",
            endpoint_port=51820,
            amnezia={"jc": 4, "jmin": 40, "jmax": 70, "s1": 15, "s2": 18, "h1": "111"},
        )
        self.assertIn("[Peer]", snippet)
        self.assertIn(_SAMPLE_PUB, snippet)
        self.assertIn("Jc = 4", snippet)

    def test_safe_log_never_prints_private(self):
        pair = wk.WgKeyPair(private_key=_SAMPLE_PRIV, public_key=_SAMPLE_PUB)
        redacted = pair.redacted()
        self.assertEqual(redacted["private_key"], "<redacted>")
        self.assertNotIn(_SAMPLE_PRIV, str(redacted))


if __name__ == "__main__":
    unittest.main()