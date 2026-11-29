# Cosign verification (roadmap D)

Release workflow `.github/workflows/release-cosign.yml` attaches `.sig` sidecars to GitHub release assets when possible (keyless OIDC).

```bash
cosign verify-blob --signature K-Pax-Setup-1.0.xx.exe.sig K-Pax-Setup-1.0.xx.exe
```

Wrappers install should call `wrappers_sign.require_signature_or_env` before unpacking. Live WRAPPERS deploy remains CONFIRM + Environment approval.
