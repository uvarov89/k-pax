"""Optional OpenTelemetry → Prometheus text bridge (roadmap F).

Defaults off. When KPAX_OTLP_ENDPOINT is unset, only in-process ops_metrics
counters are exposed via render_prometheus(). No SaaS purchase required.
"""
from __future__ import annotations

import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import ops_metrics


def render_prometheus() -> str:
    lines = [
        "# HELP kpax_ops_counter Allowlisted ops counters (no PII).",
        "# TYPE kpax_ops_counter counter",
    ]
    for key, value in sorted(ops_metrics.snapshot().items()):
        # key form: name|node=label
        name, _, rest = key.partition("|")
        node = "unknown"
        if rest.startswith("node="):
            node = rest[5:]
        safe_name = "".join(ch if ch.isalnum() or ch == "_" else "_" for ch in name)
        safe_node = "".join(ch if ch.isalnum() or ch in "-_" else "_" for ch in node)
        lines.append(f'kpax_ops_counter{{name="{safe_name}",node="{safe_node}"}} {int(value)}')
    return "\n".join(lines) + "\n"


def otlp_enabled() -> bool:
    return ops_metrics.otlp_configured(os.environ.get("KPAX_OTLP_ENDPOINT"))


class _Handler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:  # noqa: N802
        if self.path not in ("/metrics", "/metrics/"):
            self.send_response(404)
            self.end_headers()
            return
        body = render_prometheus().encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; version=0.0.4")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format: str, *args) -> None:  # noqa: A003
        return


def serve_forever(host: str = "127.0.0.1", port: int = 9100) -> None:
    httpd = ThreadingHTTPServer((host, port), _Handler)
    httpd.serve_forever()


if __name__ == "__main__":
    serve_forever()
