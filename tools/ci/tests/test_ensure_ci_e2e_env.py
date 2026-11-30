#!/usr/bin/env python3
"""Offline contract: ensure_ci_e2e_env must emit distinct RU and RU2 fronts."""
from __future__ import annotations

import importlib.util
import json
import sqlite3
import tempfile
import unittest
from pathlib import Path


def _load_mod():
    path = Path(__file__).resolve().parents[1] / "wrappers" / "scripts" / "ensure_ci_e2e_env.py"
    spec = importlib.util.spec_from_file_location("ensure_ci_e2e_env", path)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    return mod


class EnsureCiE2eEnvRuRu2(unittest.TestCase):
    def test_writes_distinct_ru_and_ru2(self) -> None:
        mod = _load_mod()
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
            root = Path(tmp)
            cfg = root / "config.json"
            db = root / "k-pax.db"
            out = root / "ci-e2e.env"
            cfg.write_text(
                json.dumps(
                    {
                        "nodes": [
                            {
                                "id": "ru",
                                "host": "195.133.45.167",
                                "self_domain": "ru.example",
                                "reality_sni": "ru.sni",
                                "pbk": "pbk-ru",
                                "sid": "sid-ru",
                            },
                            {
                                "id": "ru2",
                                "host": "152.228.112.142",
                                "self_domain": "ru2.example",
                                "reality_sni": "ru2.sni",
                                "pbk": "pbk-ru2",
                                "sid": "sid-ru2",
                            },
                            {
                                "id": "de",
                                "host": "31.77.116.51",
                                "reality_sni": "de.sni",
                                "pbk": "pbk-de",
                                "sid": "sid-de",
                            },
                            {
                                "id": "fi",
                                "host": "144.31.169.6",
                                "reality_sni": "fi.sni",
                                "pbk": "pbk-fi",
                                "sid": "sid-fi",
                            },
                            {
                                "id": "pl",
                                "host": "2.26.225.213",
                                "reality_sni": "pl.sni",
                                "pbk": "pbk-pl",
                                "sid": "sid-pl",
                            },
                        ]
                    }
                ),
                encoding="utf-8",
            )
            conn = sqlite3.connect(str(db))
            conn.execute(
                "CREATE TABLE users (public_id TEXT, token TEXT, uuid TEXT, "
                "created_at INT, expires_at INT, active INT)"
            )
            conn.commit()
            conn.close()
            mod.CFG = cfg
            mod.DB = db
            mod.OUT = out
            mod.main()
            env = {
                k: v
                for line in out.read_text(encoding="utf-8").splitlines()
                if "=" in line and not line.lstrip().startswith("#")
                for k, v in [line.split("=", 1)]
            }
            # Connect hosts are node IPs (self_domain is SNI-only).
            self.assertEqual(env["E2E_RU_HOST"], "195.133.45.167")
            self.assertEqual(env["E2E_FRONT_HOST"], "195.133.45.167")
            self.assertEqual(env["E2E_RU2_HOST"], "152.228.112.142")
            self.assertEqual(env["E2E_RU_SNI"], "ru.sni")
            self.assertEqual(env["E2E_RU2_SNI"], "ru2.sni")
            self.assertNotEqual(env["E2E_RU_HOST"], env["E2E_RU2_HOST"])
            self.assertNotEqual(env["E2E_RU_PBK"], env["E2E_RU2_PBK"])
            self.assertEqual(env["E2E_EXPECT_DE_IP"], "31.77.116.51")

    def test_refuses_missing_ru2(self) -> None:
        mod = _load_mod()
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
            root = Path(tmp)
            cfg = root / "config.json"
            db = root / "k-pax.db"
            out = root / "ci-e2e.env"
            cfg.write_text(
                json.dumps(
                    {
                        "nodes": [
                            {
                                "id": "ru",
                                "host": "195.133.45.167",
                                "self_domain": "ru.example",
                                "reality_sni": "ru.sni",
                                "pbk": "pbk-ru",
                                "sid": "sid-ru",
                            },
                            {
                                "id": "de",
                                "host": "31.77.116.51",
                                "reality_sni": "de.sni",
                                "pbk": "pbk-de",
                                "sid": "sid-de",
                            },
                            {
                                "id": "fi",
                                "host": "144.31.169.6",
                                "reality_sni": "fi.sni",
                                "pbk": "pbk-fi",
                                "sid": "sid-fi",
                            },
                            {
                                "id": "pl",
                                "host": "2.26.225.213",
                                "reality_sni": "pl.sni",
                                "pbk": "pbk-pl",
                                "sid": "sid-pl",
                            },
                        ]
                    }
                ),
                encoding="utf-8",
            )
            conn = sqlite3.connect(str(db))
            conn.execute(
                "CREATE TABLE users (public_id TEXT, token TEXT, uuid TEXT, "
                "created_at INT, expires_at INT, active INT)"
            )
            conn.commit()
            conn.close()
            mod.CFG = cfg
            mod.DB = db
            mod.OUT = out
            with self.assertRaises(SystemExit) as ctx:
                mod.main()
            self.assertEqual(ctx.exception.code, 1)


if __name__ == "__main__":
    unittest.main()
