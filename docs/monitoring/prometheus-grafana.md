# Prometheus / Grafana templates (roadmap F)

Self-hosted templates only — **do not purchase Grafana Cloud** unless the owner asks.

## Compose sketch

```yaml
# docs/monitoring/compose.prometheus-grafana.yml
services:
  prometheus:
    image: prom/prometheus:v2.54.1
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
    ports: ["9090:9090"]
  grafana:
    image: grafana/grafana:11.2.0
    ports: ["3000:3000"]
    environment:
      GF_SECURITY_ADMIN_PASSWORD: change-me
```

## prometheus.yml scrape (ops_metrics)

Panel exposes allowlisted counters at `GET /internal/ops-metrics` (Bearer `limit_secret`).
Use a short exporter or scrape via a local bridge — never scrape UUIDs or destinations.

OTLP export remains off unless `KPAX_OTLP_ENDPOINT=https://…` is set (`ops_metrics.otlp_configured`).

## k6

Run `tools/load/k6_staging_smoke.js` only against staging/localhost. Record measured baselines on #29 — do not claim SLO numbers without a run.
