# Windows WFP kill switch — fail-closed design

Default **OFF** in Dart (`WindowsWfpKillSwitch.defaultEnabled` / `windowsExperimentalWfp`).

## Components

| Piece | Role |
|-------|------|
| `windows/runner/wfp_kill_switch.cpp` | Persistent WFP provider/sublayer/filters (allow VPN exe + loopback, BLOCK other outbound) |
| `HKLM\SOFTWARE\K-Pax\KillSwitch` | `Armed`, `ExePath`, `HeartbeatUtc` |
| `windows/wfp_service/wfp_watchdog_main.cpp` | Independent SCM service `KpaxWfpWatchdog` — re-asserts filters while Armed |
| Inno `[UninstallRun]` | `sc stop/delete` + `wfp_watchdog.exe --uninstall-cleanup` |

## Crash vs disconnect

- **Crash / kill UI / kill engine:** filters remain (persistent); watchdog re-applies if stripped while Armed.
- **Explicit disconnect / disableKillSwitch:** `Disable()` clears filters and disarms registry.
- **Process OnDestroy:** does **not** clear (fail-closed).
- **Uninstall:** cleanup restores network.

## Recovery if stuck blocked

Elevated:

```bat
wfp_watchdog.exe --uninstall-cleanup
sc stop KpaxWfpWatchdog
sc delete KpaxWfpWatchdog
```

Or reinstall/uninstall the app (Inno UninstallRun).

## Acceptance

Code + contract tests = in-tree. Physical leak matrix (crash/sleep/roam/reboot/DNS/IPv6) remains owner status-7.
