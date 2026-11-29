# Emergency ops v1 — phone operations

This PR adds read-only route audit and recovery planning. No production changes or arbitrary shell access.
Requires one-time installation on the trusted root panel console: use the existing tools/ci/bootstrap_wrappers_on_panel.sh with a root-owned checkout of the reviewed wrappers. Merging alone does not install VPS tools. Do not widen sudoers.

## Commands
- /kpax route-audit target=pl (also de, fi): separate RU/RU2 direct-IP probes and direct exit, exact egress, outbound identity vs exit inbound membership and flow, CI-E2E identity membership.
- /kpax route-plan target=pl: read-only, computes digest for a candidate only when both fronts agree, the credential is not a panel customer, and the same named non-customer identity already exists on a working sibling. Refuses ambiguity. Does not apply changes.
- Existing /kpax config-get, config, dns-check, health, diag, e2e, backup, restore-drill, node-ops remain.

## Incident order
1. Audit; preserve healthy paths. Record exact expected egress; TCP alone is not success.
2. Back up the affected configuration and verify backup; no credential in Issues.
3. Plan and review scoped changes. Do not blindly rotate keys, sync all users or restart all nodes.
4. Apply with production approval and exact-backup rollback; validate, probe direct and each front; retain only verified improvement. If SSH is lost, rely on local timer; never treat canceled timer as evidence of working config.
5. Verify after timer window. Record result and remaining faults.

## Pending
Guarded mutation for verified relay identity, exact-backup transactional rollback, wrapper upgrade channel and independent panel-loss recovery need implementation and testing. Existing deadman uses newest backup rather than exact backup and must be corrected before relying on it for overlapping changes. Provider outage/lost GitHub/panel access requires independent operator recovery, not an unrestricted SSH endpoint.
