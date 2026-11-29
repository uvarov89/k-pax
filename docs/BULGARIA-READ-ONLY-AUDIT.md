# Bulgaria (bg) — read-only audit (no config change)

**Date:** 2026-11-29. **No production mutate.**

## Documented inventory

| Item | Value | Confidence |
|------|-------|------------|
| Exit IP | `79.124.7.111` | Docs `INFRASTRUCTURE.md` |
| Hostname | `img.nastolkashop.store` | Docs |
| Panel label | «Болгария» (`country_name` / exits map) | Code `panel.py` |
| Config flag (docs) | `enabled: false` **CONFIRMED** in INFRASTRUCTURE | Docs — **live `config.json` not re-fetched this pass** |
| Inclusion in subscriptions | `node_enabled(node)` gates exits/fronts / `links_for` | Code |

## Live user signal (pre-fix analytics, not a new E2E)

Analytics [46268440537](https://github.com/uvarov89/k-pax/actions/runs/46268440537) `connect_ok_by_country`:

- fi 41, de 41, **bg 26**, pl 6

Interpretation: some field clients still successfully report `connect_ok` with `country_id=bg`. That can mean:

1. Production `config.json` still has `bg` enabled (docs stale), or
2. Clients hold older subscription JSON that still lists BG nodes, or
3. Country id is sticky from a remembered last location while the active path differs (less likely for `connect_ok` country_id).

## Routes

| Path | Status this pass |
|------|------------------|
| Direct BG SoftProbe | **Not run** (would need `/kpax route-audit target=bg` or diagnose — owner approve; target may be unsupported if node disabled) |
| Transit via RU/RU2 → BG | **Not run** |
| DE/FI/PL matrix | Previously VERIFIED in `ACCEPTANCE-TESTS.md` (not re-run here) |

## Recommendation (awaiting owner)

1. Read-only: `/kpax config-get` / inventory whether `nodes.bg.enabled` is true on panel.
2. If disabled but users still connect: prefer subscription refresh + client sticky audit over re-enabling blindly.
3. If enabled and flaky: SoftProbe direct + RU + RU2 with `REQUESTED_TARGET=bg` before any repair.
4. **Do not** toggle `enabled` or Reality keys without explicit approve.
