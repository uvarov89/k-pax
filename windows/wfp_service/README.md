# KpaxWfpWatchdog

Independent Windows service that keeps **persistent** WFP kill-switch filters
fail-closed when the Flutter UI or VPN engine process crashes.

- Registry arm: `HKLM\SOFTWARE\K-Pax\KillSwitch` (`Armed`, `ExePath`, `HeartbeatUtc`)
- Clear on uninstall: `wfp_watchdog.exe --uninstall-cleanup`
- Default kill switch remains **OFF** in the app until the user opts in

Build (elevated VS / Build Tools):

```bat
cl /EHsc /O2 /DUNICODE /D_UNICODE wfp_watchdog_main.cpp /Fe:wfp_watchdog.exe /link fwpuclnt.lib rpcrt4.lib advapi32.lib
```

Install (elevated, after shipping the exe next to the app):

```bat
sc create KpaxWfpWatchdog binPath= "C:\Program Files\K-Pax\wfp_watchdog.exe" start= auto
sc start KpaxWfpWatchdog
```

Uninstall clears filters via Inno `[UninstallRun]`.
