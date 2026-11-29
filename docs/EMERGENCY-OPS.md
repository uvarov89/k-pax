# Emergency ops v1 — phone operations

This PR adds route audit, recovery planning, and guarded targeted repair. No production changes or arbitrary shell access.
Requires one-time installation on the trusted root panel console: use the existing tools/ci/bootstrap_wrappers_on_panel.sh with a root-owned checkout of the reviewed wrappers. Merging alone does not install VPS tools. Do not widen sudoers.

## Commands
- /kpax route-audit target=pl (also de, fi): separate RU/RU2 direct-IP probes and direct exit, exact egress, outbound identity vs exit inbound membership and flow, CI-E2E identity membership.
- /kpax route-plan target=pl: read-only, computes digest for a candidate only when both fronts agree, the credential is not a panel customer, and the same named non-customer identity already exists on a working sibling. Refuses ambiguity. Does not apply changes.
- /kpax route-repair target=pl digest=<PLAN_DIGEST> plus CONFIRM: ROUTEREPAIR: production approval, exact reviewed plan, targeted missing shared service UUID only. The changed exit is backed up and validated; a local 10-minute timer is armed before install. Commit only if direct and every previously good path remain good and at least one failed front recovers. Remaining failure is reported DEGRADED, not green. No arbitrary credential input. If concurrent config edits occur, refuse automatic overwrite and require reconciliation.
- Existing /kpax config-get, config, dns-check, health, diag, e2e, backup, restore-drill, node-ops remain.

## Incident order
1. Audit; preserve healthy paths. Record exact expected egress; TCP alone is not success.
2. Back up the affected configuration and verify backup; no credential in Issues.
3. Plan and review scoped changes. Do not blindly rotate keys, sync all users or restart all nodes.
4. Apply with production approval and exact-backup rollback; validate, probe direct and each front; retain only verified improvement. If SSH is lost, rely on local timer; never treat canceled timer as evidence of working config.
5. Verify after timer window. Record result and remaining faults.

## Pending
The new route repair uses its own exact-backup timer. Wrapper upgrade channel and independent panel-loss recovery still need implementation and testing. Route repair transaction and SSH-loss behavior require a safe isolated drill before production use. General deadman now binds the exact transaction backup, refuses overlapping armed timers, reports rollback errors, and arms before config install/restart. These changes still require isolated live drills, including migration from existing timers. Provider outage/lost GitHub/panel access requires independent operator recovery, not an unrestricted SSH endpoint.
