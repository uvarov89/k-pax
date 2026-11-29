#ifndef RUNNER_WFP_KILL_SWITCH_H_
#define RUNNER_WFP_KILL_SWITCH_H_

#include <string>

// Feature-flagged Windows Filtering Platform kill switch (default OFF in Dart).
//
// Fail-closed design:
// - Filters are **persistent** (survive app / VPN-engine process death).
// - Armed state is stored under HKLM so a watchdog service can re-assert.
// - Explicit Disable() / uninstall clear path restores network.
// - Enable failure never leaves a partial BLOCK without allowlist.
namespace kpax_wfp {

bool Enable(const std::wstring& vpn_exe_path);
void Disable();
bool IsActive();
bool FilterSetHealthy();

// Uninstall / recovery: clear filters + disarm registry (idempotent).
void UninstallCleanup();

// Heartbeat so the watchdog knows the UI is alive (optional).
void TouchHeartbeat();

}  // namespace kpax_wfp

#endif  // RUNNER_WFP_KILL_SWITCH_H_
