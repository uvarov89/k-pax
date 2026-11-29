#!/usr/bin/env python3
import json
import tempfile
import unittest
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from semgrep_report import summarize, redact_path  # noqa: E402


class SemgrepReportTests(unittest.TestCase):
    def test_pass(self):
        rc, text = summarize({"results": [], "errors": []})
        self.assertEqual(rc, 0)
        self.assertIn("STATUS=PASS", text)
        self.assertIn("semgrep_findings=0", text)

    def test_findings_no_snippets(self):
        payload = {
            "results": [
                {
                    "check_id": "kpax.subprocess-shell-true",
                    "path": "/secret/server/panel.py",
                    "start": {"line": 10},
                    "extra": {
                        "message": "bad",
                        "lines": "subprocess.run('x', shell=True)",
                    },
                }
            ],
            "errors": [],
        }
        rc, text = summarize(payload)
        self.assertEqual(rc, 1)
        self.assertIn("STATUS=FINDINGS", text)
        self.assertNotIn("panel.py", text)
        self.assertNotIn("shell=True", text)
        self.assertNotIn("/secret", text)

    def test_scanner_error(self):
        rc, text = summarize({"results": [], "errors": [{"message": "boom"}]})
        self.assertEqual(rc, 2)
        self.assertIn("STATUS=SCANNER_ERROR", text)
        self.assertNotIn("boom", text)

    def test_redact_path(self):
        self.assertEqual(redact_path(r"C:\a\b\panel.py"), "<file.py>")

    def test_cli_invalid_json(self):
        with tempfile.TemporaryDirectory() as td:
            bad = Path(td) / "x.json"
            bad.write_text("{not-json", encoding="utf-8")
            import subprocess

            p = subprocess.run(
                [sys.executable, str(ROOT / "semgrep_report.py"), str(bad)],
                capture_output=True,
                text=True,
            )
            self.assertEqual(p.returncode, 2)
            self.assertIn("STATUS=SCANNER_ERROR", p.stdout)
            self.assertNotIn("not-json", p.stdout)


if __name__ == "__main__":
    unittest.main()
