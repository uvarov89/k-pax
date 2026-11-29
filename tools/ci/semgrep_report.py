#!/usr/bin/env python3
"""Summarize Semgrep JSON for public CI logs without code snippets or paths."""
from __future__ import annotations

import json
import sys
from pathlib import Path


def redact_path(path: str) -> str:
    name = Path(path).name
    if not name:
        return "<file>"
    # Keep extension only for triage class, not full path.
    suf = Path(name).suffix
    return f"<file{suf}>" if suf else "<file>"


def summarize(payload: dict) -> tuple[int, str]:
    results = payload.get("results") or []
    errors = payload.get("errors") or []
    by_rule: dict[str, int] = {}
    for item in results:
        rid = str(item.get("check_id") or "unknown")
        # Drop any path/line/message bodies from public summary.
        by_rule[rid] = by_rule.get(rid, 0) + 1
    lines = [
        f"semgrep_findings={len(results)}",
        f"semgrep_errors={len(errors)}",
    ]
    for rid in sorted(by_rule):
        lines.append(f"rule={rid} count={by_rule[rid]}")
    # Scanner infrastructure errors are distinct from rule findings.
    if errors and not results:
        return 2, "\n".join(lines) + "\nSTATUS=SCANNER_ERROR\n"
    if results:
        return 1, "\n".join(lines) + "\nSTATUS=FINDINGS\n"
    return 0, "\n".join(lines) + "\nSTATUS=PASS\n"


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("usage: semgrep_report.py <semgrep.json>", file=sys.stderr)
        return 2
    path = Path(argv[1])
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        print(f"semgrep_report: failed to parse results ({type(exc).__name__})")
        print("STATUS=SCANNER_ERROR")
        return 2
    if not isinstance(payload, dict):
        print("semgrep_report: unexpected JSON shape")
        print("STATUS=SCANNER_ERROR")
        return 2
    rc, text = summarize(payload)
    sys.stdout.write(text)
    return rc


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
