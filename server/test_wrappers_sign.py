#!/usr/bin/env python3
from __future__ import annotations

import os
import tempfile
import unittest
from pathlib import Path

import wrappers_sign as ws


class WrappersSignTests(unittest.TestCase):
    def test_sha256_and_sidecar(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            tar = Path(td) / "wrappers.tgz"
            tar.write_bytes(b"abc")
            self.assertEqual(
                ws.sha256_file(tar),
                "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
            )
            with self.assertRaises(RuntimeError):
                ws.require_signature_or_env(tar)
            os.environ["KPAX_WRAPPERS_ALLOW_UNSIGNED"] = "1"
            try:
                ws.require_signature_or_env(tar)
            finally:
                os.environ.pop("KPAX_WRAPPERS_ALLOW_UNSIGNED", None)
            sig = ws.signature_sidecar_path(tar)
            sig.write_text("cosign-placeholder\n", encoding="utf-8")
            ws.require_signature_or_env(tar)


if __name__ == "__main__":
    unittest.main()
