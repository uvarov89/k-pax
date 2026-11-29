#!/usr/bin/env python3
"""Offline tests for reserve Ed25519 signer (skips if PyNaCl missing)."""
from __future__ import annotations

import unittest

try:
    from nacl.signing import SigningKey

    HAS_NACL = True
except ImportError:
    HAS_NACL = False

import reserve_signer as rs


@unittest.skipUnless(HAS_NACL, "PyNaCl not installed")
class ReserveSignerTests(unittest.TestCase):
    def setUp(self) -> None:
        self.sk = SigningKey.generate()
        self.pub = bytes(self.sk.verify_key).hex()

    def test_sign_verify_roundtrip(self) -> None:
        canonical = rs.build_payload(
            brand="kpax",
            endpoints=["https://localhost/reserve"],
            version=3,
        )
        sig = rs.sign_payload(canonical, sk=self.sk)
        self.assertTrue(rs.verify_payload(canonical, sig, self.pub))
        self.assertFalse(rs.verify_payload(canonical, "00" * 64, self.pub))

    def test_envelope_shape(self) -> None:
        env = rs.envelope("{}", "ab" * 32)
        self.assertEqual(set(env), {"payload", "signature"})


class ReserveSignerImportTests(unittest.TestCase):
    def test_fingerprint_length(self) -> None:
        fp = rs.fingerprint_pub("11" * 32)
        self.assertEqual(len(fp), 16)


if __name__ == "__main__":
    unittest.main()
