#ifndef RUNNER_WFP_KILL_SWITCH_H_
#define RUNNER_WFP_KILL_SWITCH_H_

#include <string>

// Feature-flagged Windows Filtering Platform kill switch.
// Default OFF from Dart. On any enable failure all filters are removed so the
// machine is never left with a stuck BLOCKALL.
namespace kpax_wfp {

// Install allowlist (VPN exe + loopback + DHCP/DNS local) then block other
// outbound ALE connect. Returns false and clears on failure.
bool Enable(const std::wstring& vpn_exe_path);

// Remove all filters/sublayer created by this module.
void Disable();

bool IsActive();

}  // namespace kpax_wfp

#endif  // RUNNER_WFP_KILL_SWITCH_H_
