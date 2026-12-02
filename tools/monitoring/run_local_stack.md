# Run local OpenTelemetry + Prometheus + Grafana (roadmap #29)

**Local only.** Bind addresses are `127.0.0.1`. Do not forward these ports to the internet.

## Prerequisites

- Docker Desktop (Windows) or Docker Engine (macOS/Linux)
- Repo root: `C:\GitHub\antirkn_vpn` (adjust paths)

## Start the stack

From repository root (PowerShell):

```powershell
docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml up -d
docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml ps
```

Bash:

```bash
docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml up -d
docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml ps
```

## Endpoints

| Service | URL |
|---------|-----|
| Mock ops metrics | http://127.0.0.1:9108/health , http://127.0.0.1:9108/internal/ops-metrics |
| Prometheus | http://127.0.0.1:9090 |
| Grafana | http://127.0.0.1:3000 (admin / `kpax-local-only`) |
| Alertmanager | http://127.0.0.1:9093 |
| OTEL collector (OTLP) | `127.0.0.1:4317` gRPC, `4318` HTTP |

## Mock server only (no Docker)

```powershell
python tools/monitoring/mock_ops_metrics_server.py --host 127.0.0.1 --port 9108
```

## Verify scrape

```powershell
curl.exe http://127.0.0.1:9108/internal/ops-metrics
curl.exe http://127.0.0.1:9090/api/v1/targets
```

Prometheus → **Status → Targets** should show `kpax_mock_ops_metrics` and `otel_collector` up.

## Stop

```powershell
docker compose -f docs/monitoring/compose.otel-prometheus-grafana.yml down
```

## Load / k6

See `tools/load/run_k6_localhost.ps1` or `tools/load/py_localhost_load.py` (results → `docs/monitoring/k6-localhost-results.md`).