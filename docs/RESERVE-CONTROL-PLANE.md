# Reserve control plane (roadmap P2.5)

Design sketch only. **Buying a second provider / VPS requires owner cost approval.**

## Goals

- Authenticated failover endpoints (see client `ReserveManifest` / P1.5).
- Independent provider access for panel DB/queue so a single VPS outage is recoverable.
- Failover drill runbook with CONFIRM gates (no silent cutover).

## Proposed shape (not provisioned)

1. **Primary** — existing panel + fleet (unchanged).
2. **Reserve** — separate provider account; read-replica or periodic encrypted DB snapshot; control API that serves signed manifests only.
3. **Secrets** — recovery keys out of GitHub (same constraint as P2.4 backups).
4. **DNS** — low-TTL failover record optional; must not break Reality fronts.

## Drill (when owner approves spend + window)

1. `/kpax health` + `route-audit` on primary (read-only).
2. Publish reserve manifest with P1.5 signer (staging first).
3. Point a canary client at reserve; SoftProbe must pass.
4. Document RTO; roll back DNS/manifest without force-push.

## Cost gate

Do not create cloud accounts, domains, or paid queues in this repository change. Request owner approval with estimated monthly cost before any purchase.

## Status

Scaffold/documentation. No reserve VPS is claimed online.
