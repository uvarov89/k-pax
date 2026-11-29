#!/usr/bin/env python3
"""Replay / correlation matrix for ops-gateway fingerprint contract (P0.4)."""
from __future__ import annotations

import unittest
from datetime import datetime, timedelta, timezone

from tools.ci.ops_replay import (
    REPLAY_WINDOW_SEC,
    comment_matches_fingerprint,
    correlation_html_comment,
    correlation_token,
    dispatch_marker_line,
    fingerprint,
    is_recent_duplicate,
)


class OpsReplayTests(unittest.TestCase):
    def test_fingerprint_normalizes_and_truncates(self):
        self.assertEqual(fingerprint("Health", "  "), "health|")
        self.assertEqual(fingerprint("e2e", "x" * 200), ("e2e|" + "x" * 200)[:180])
        self.assertEqual(len(fingerprint("diag", "a" * 500)), 180)

    def test_distinct_args_are_distinct_fingerprints(self):
        a = fingerprint("config-get", "kind=panel")
        b = fingerprint("config-get", "kind=ci-drill")
        self.assertNotEqual(a, b)
        self.assertTrue(a.startswith("config-get|"))

    def test_correlation_binds_issue_gateway_and_fp(self):
        fp = fingerprint("diag", "")
        tok = correlation_token(29, 46231869993, fp)
        self.assertEqual(tok, f"issue-29|gw-46231869993|fp-{fp}")
        self.assertIn("uncorrelated", correlation_html_comment(tok, None))
        self.assertIn("run-99", correlation_html_comment(tok, "99"))

    def test_marker_line_format(self):
        fp = fingerprint("health", "")
        line = dispatch_marker_line(fp)
        self.assertTrue(line.startswith("<!-- kpax-ops-dispatch: "))
        self.assertTrue(line.endswith(" -->"))
        self.assertTrue(comment_matches_fingerprint(line + "\nok", fp))
        self.assertTrue(comment_matches_fingerprint(f"x fp-{fp} y", fp))
        self.assertFalse(comment_matches_fingerprint("unrelated", fp))

    def test_replay_window_matrix(self):
        now = datetime(2026, 11, 29, 12, 0, tzinfo=timezone.utc)
        fp = fingerprint("health", "")
        within = (now - timedelta(minutes=14)).strftime("%Y-%m-%dT%H:%M:%SZ")
        outside = (now - timedelta(minutes=16)).strftime("%Y-%m-%dT%H:%M:%SZ")
        other_fp = fingerprint("diag", "")

        comments = [
            {"body": dispatch_marker_line(fp), "created_at": within},
        ]
        self.assertTrue(is_recent_duplicate(comments, fp, now=now))

        comments_old = [
            {"body": dispatch_marker_line(fp), "created_at": outside},
        ]
        self.assertFalse(is_recent_duplicate(comments_old, fp, now=now))

        comments_other = [
            {"body": dispatch_marker_line(other_fp), "created_at": within},
        ]
        self.assertFalse(is_recent_duplicate(comments_other, fp, now=now))

        # Correlation-only comment still counts as same fingerprint (fp-…)
        corr_body = correlation_html_comment(
            correlation_token(1, 2, fp), "9"
        )
        self.assertTrue(
            is_recent_duplicate(
                [{"body": corr_body, "created_at": within}], fp, now=now
            )
        )

        self.assertEqual(REPLAY_WINDOW_SEC, 15 * 60)


if __name__ == "__main__":
    unittest.main()
