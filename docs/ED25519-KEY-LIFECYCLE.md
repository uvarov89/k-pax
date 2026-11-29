# Ed25519 key lifecycle (release + reserve manifests)

**Never commit private keys.** Client embeds **public** keys only in `lib/core/crypto/trust_roots.dart`.

## Generate (offline)

```text
python tools/security/ed25519_rotate_dry_run.py
```

Prints **public hex only** — store matching SK in GitHub Actions secrets:

| Secret | Purpose |
|--------|---------|
| `KPAX_RELEASE_ED25519_SK_HEX` | Update + DNS Shield list publisher |
| `KPAX_RESERVE_ED25519_SK_HEX` | Reserve/failover manifest publisher |

## Load into GH secrets

1. Generate keypair on an air-gapped or trusted machine.
2. Paste SK hex into repo **Environment / Actions secrets** (not Issues, not chat).
3. Update embedded public hex in `trust_roots.dart` via reviewed PR.

## Rotate (dual-root window)

1. Publish new public key in app **before** retiring old signer.
2. Sign manifests with **both** keys during overlap (server side).
3. Client: `Ed25519DualRootVerifier` accepts either key (`test/ed25519_lifecycle_test.dart`).
4. After fleet min-version passes, remove old public key from app + stop old SK.

## Revoke

1. Remove compromised SK from GH secrets immediately.
2. Ship app hotfix dropping compromised public key (fail-closed verify).
3. Re-sign all active manifests with new key.

## Repo hygiene

```text
python tools/security/ed25519_leak_scan.py
```

Scans for 64-byte hex private-key-shaped material near trust roots. Fails if suspicious patterns or `*-ed25519-secrets*.json` tracked in git.

Local secret files: `*-ed25519-secrets*.json` (gitignored).