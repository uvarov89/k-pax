#!/usr/bin/env python3
"""Fallback localhost load when k6 is not installed (roadmap #29)."""
from __future__ import annotations

import statistics
import threading
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from pathlib import Path

BASE = "http://127.0.0.1:9108/health"
VUS = 5
DURATION_SEC = 15.0
REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "docs" / "monitoring" / "k6-localhost-results.md"

_stop = threading.Event()


def _one_request() -> tuple[bool, float]:
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(BASE, timeout=5) as resp:
            ok = resp.status == 200 and b'"ok"' in resp.read()
    except (urllib.error.URLError, TimeoutError):
        ok = False
    return ok, (time.perf_counter() - t0) * 1000.0


def _worker(latencies: list[float], checks_ok: list[int]) -> None:
    while not _stop.is_set():
        ok, ms = _one_request()
        latencies.append(ms)
        checks_ok.append(1 if ok else 0)
        time.sleep(0.1)


def main() -> None:
    latencies: list[float] = []
    checks_ok: list[int] = []
    started = time.perf_counter()
    deadline = started + DURATION_SEC

    with ThreadPoolExecutor(max_workers=VUS) as pool:
        futures = [pool.submit(_worker, latencies, checks_ok) for _ in range(VUS)]
        while time.perf_counter() < deadline:
            time.sleep(0.2)
        _stop.set()
        for f in as_completed(futures, timeout=5):
            f.result()

    elapsed = max(time.perf_counter() - started, 0.001)
    total = len(checks_ok)
    check_rate = sum(checks_ok) / total if total else 0.0
    fail_rate = 1.0 - check_rate
    rps = total / elapsed
    p95 = statistics.quantiles(latencies, n=20)[18] if len(latencies) >= 20 else (
        max(latencies) if latencies else 0.0
    )

    ts = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    md = "\n".join(
        [
            "# k6 localhost results",
            "",
            f"_Measured: {ts} (Python fallback — k6 not required)_",
            "",
            "| Field | Value |",
            "|-------|-------|",
            "| runner | py_localhost_load |",
            f"| vus | {VUS} |",
            f"| duration | {DURATION_SEC}s |",
            f"| http_req_duration p95 (ms) | {p95:.2f} |",
            f"| checks rate | {check_rate:.4f} |",
            f"| http_req_failed rate | {fail_rate:.4f} |",
            f"| approx RPS | {rps:.2f} |",
            f"| total requests | {total} |",
            f"| base_url | {BASE} |",
            "",
        ]
    )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(md, encoding="utf-8")
    print(md)


if __name__ == "__main__":
    main()