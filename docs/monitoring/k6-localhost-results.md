# k6 localhost results

_Measured: 2026-11-29T11:38:23Z (Python fallback — k6 not on PATH)_

| Field | Value |
|-------|-------|
| runner | py_localhost_load |
| vus | 5 |
| duration | 15.0s |
| http_req_duration p95 (ms) | 25.16 |
| checks rate | 1.0000 |
| http_req_failed rate | 0.0000 |
| approx RPS | 46.16 |
| total requests | 700 |
| base_url | http://127.0.0.1:9108/health |

## Monitoring stack (same session)

`docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml up -d` — containers started.

HTTP probes (all **200**): mock `/health` `:9108`, Prometheus `/-/ready` `:9090`, Grafana `/api/health` `:3000`, Alertmanager `/-/ready` `:9093`.
