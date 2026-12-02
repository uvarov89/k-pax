#!/usr/bin/env python3
"""Local mock panel ops metrics (roadmap #29).

Serves allowlisted Prometheus text at GET /internal/ops-metrics and GET /health.
Uses server.ops_metrics — no real panel, no secrets.
"""
from __future__ import annotations

import argparse
import random
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

_REPO_ROOT = Path(__file__).resolve().parents[2]
if str(_REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(_REPO_ROOT))
if str(_REPO_ROOT / "server") not in sys.path:
    sys.path.insert(0, str(_REPO_ROOT / "server"))

import ops_metrics  # noqa: E402


def _seed_demo_counters() -> None:
    ops_metrics.reset_for_tests()
    for _ in range(12):
        ops_metrics.incr("softprobe_ok", node="mock")
    ops_metrics.incr("softprobe_fail", node="mock")
    ops_metrics.incr("connect_ok", node="mock", amount=20)
    ops_metrics.incr("connect_fail", node="mock", amount=2)
    ops_metrics.incr("payment_granted", node="mock")
    ops_metrics.incr("payment_duplicate", node="mock")
    ops_metrics.incr("wrappers_install_ok", node="mock")
    ops_metrics.incr("wrappers_install_fail", node="mock")


def _jitter_loop() -> None:
    names = (
        "softprobe_ok",
        "softprobe_fail",
        "connect_ok",
        "connect_fail",
        "payment_granted",
        "wrappers_install_ok",
    )
    while True:
        time.sleep(5.0)
        try:
            ops_metrics.incr(random.choice(names), node="mock")
        except ValueError:
            pass


class _Handler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:  # noqa: N802
        path = self.path.split("?", 1)[0]
        if path == "/health":
            body = b'{"ok":true,"service":"mock_ops_metrics"}\n'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if path in ("/internal/ops-metrics", "/metrics", "/metrics/"):
            body = ops_metrics.prometheus_text().encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; version=0.0.4")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        self.send_response(404)
        self.end_headers()

    def log_message(self, format: str, *args) -> None:  # noqa: A003
        return


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=9108)
    args = parser.parse_args()

    _seed_demo_counters()
    t = threading.Thread(target=_jitter_loop, daemon=True)
    t.start()

    httpd = ThreadingHTTPServer((args.host, args.port), _Handler)
    print(f"mock_ops_metrics listening on http://{args.host}:{args.port}", flush=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()