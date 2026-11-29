#include "wfp_kill_switch.h"

#include <windows.h>
#include <fwpmu.h>
#include <initguid.h>

#include <vector>

#pragma comment(lib, "fwpuclnt.lib")
#pragma comment(lib, "rpcrt4.lib")

namespace kpax_wfp {
namespace {

// Unique provider / sublayer GUIDs for K-Pax / X-Plm WFP filters.
// {A7C0KPAX-0001-4B2E-9F01-WFPKILLSW01}
DEFINE_GUID(kProviderGuid,
            0xa7c01a01,
            0x0001,
            0x4b2e,
            0x9f,
            0x01,
            0x57,
            0x46,
            0x50,
            0x4b,
            0x53,
            0x01);
DEFINE_GUID(kSublayerGuid,
            0xa7c01a02,
            0x0001,
            0x4b2e,
            0x9f,
            0x01,
            0x57,
            0x46,
            0x50,
            0x4b,
            0x53,
            0x02);

HANDLE g_engine = nullptr;
bool g_active = false;
std::vector<UINT64> g_filter_ids;

void ClearFiltersUnlocked() {
  if (g_engine == nullptr) {
    g_active = false;
    g_filter_ids.clear();
    return;
  }
  for (UINT64 id : g_filter_ids) {
    FwpmFilterDeleteById0(g_engine, id);
  }
  g_filter_ids.clear();
  FwpmSubLayerDeleteByKey0(g_engine, &kSublayerGuid);
  FwpmProviderDeleteByKey0(g_engine, &kProviderGuid);
  FwpmEngineClose0(g_engine);
  g_engine = nullptr;
  g_active = false;
}

bool AddFilter(const FWPM_FILTER0& filter) {
  UINT64 id = 0;
  const DWORD st = FwpmFilterAdd0(g_engine, &filter, nullptr, &id);
  if (st != ERROR_SUCCESS) {
    return false;
  }
  g_filter_ids.push_back(id);
  return true;
}

bool PermitAppId(const FWP_BYTE_BLOB* app_id, UINT16 layer) {
  FWPM_FILTER0 filter{};
  FWPM_FILTER_CONDITION0 cond{};
  cond.fieldKey = FWPM_CONDITION_ALE_APP_ID;
  cond.matchType = FWP_MATCH_EQUAL;
  cond.conditionValue.type = FWP_BYTE_BLOB_TYPE;
  cond.conditionValue.byteBlob = const_cast<FWP_BYTE_BLOB*>(app_id);

  filter.layerKey = layer == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                               : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
  filter.subLayerKey = kSublayerGuid;
  filter.displayData.name = const_cast<wchar_t*>(L"K-Pax allow VPN process");
  filter.action.type = FWP_ACTION_PERMIT;
  filter.weight.type = FWP_UINT8;
  filter.weight.uint8 = 15;  // higher than block
  filter.numFilterConditions = 1;
  filter.filterCondition = &cond;
  filter.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT;
  return AddFilter(filter);
}

bool PermitLoopback(UINT16 layer) {
  FWPM_FILTER0 filter{};
  FWPM_FILTER_CONDITION0 cond{};
  cond.fieldKey = FWPM_CONDITION_FLAGS;
  cond.matchType = FWP_MATCH_FLAGS_ALL_SET;
  cond.conditionValue.type = FWP_UINT32;
  cond.conditionValue.uint32 = FWP_CONDITION_FLAG_IS_LOOPBACK;

  filter.layerKey = layer == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                               : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
  filter.subLayerKey = kSublayerGuid;
  filter.displayData.name = const_cast<wchar_t*>(L"K-Pax allow loopback");
  filter.action.type = FWP_ACTION_PERMIT;
  filter.weight.type = FWP_UINT8;
  filter.weight.uint8 = 14;
  filter.numFilterConditions = 1;
  filter.filterCondition = &cond;
  filter.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT;
  return AddFilter(filter);
}

bool BlockAll(UINT16 layer) {
  FWPM_FILTER0 filter{};
  filter.layerKey = layer == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                               : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
  filter.subLayerKey = kSublayerGuid;
  filter.displayData.name = const_cast<wchar_t*>(L"K-Pax block outbound");
  filter.action.type = FWP_ACTION_BLOCK;
  filter.weight.type = FWP_UINT8;
  filter.weight.uint8 = 1;
  filter.numFilterConditions = 0;
  filter.filterCondition = nullptr;
  filter.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT;
  return AddFilter(filter);
}

}  // namespace

bool Enable(const std::wstring& vpn_exe_path) {
  // Always start from a clean slate — never stack filters.
  Disable();
  if (vpn_exe_path.empty()) {
    return false;
  }

  DWORD st = FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, nullptr,
                             &g_engine);
  if (st != ERROR_SUCCESS || g_engine == nullptr) {
    g_engine = nullptr;
    return false;
  }

  FWPM_SESSION0 session{};
  // Best-effort: dynamic session dies with process → auto network recovery if
  // the VPN process crashes without calling Disable.
  session.flags = FWPM_SESSION_FLAG_DYNAMIC;

  // Re-open with dynamic session so filters are torn down on process exit.
  FwpmEngineClose0(g_engine);
  g_engine = nullptr;
  st = FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, &session,
                       &g_engine);
  if (st != ERROR_SUCCESS || g_engine == nullptr) {
    g_engine = nullptr;
    return false;
  }

  FWPM_PROVIDER0 provider{};
  provider.providerKey = kProviderGuid;
  provider.displayData.name = const_cast<wchar_t*>(L"K-Pax WFP provider");
  // Non-persistent: pairs with FWPM_SESSION_FLAG_DYNAMIC for crash recovery.
  provider.flags = 0;
  st = FwpmProviderAdd0(g_engine, &provider, nullptr);
  if (st != ERROR_SUCCESS && st != FWP_E_ALREADY_EXISTS) {
    ClearFiltersUnlocked();
    return false;
  }

  FWPM_SUBLAYER0 sublayer{};
  sublayer.subLayerKey = kSublayerGuid;
  sublayer.displayData.name = const_cast<wchar_t*>(L"K-Pax kill switch");
  sublayer.providerKey = const_cast<GUID*>(&kProviderGuid);
  sublayer.weight = 0x200;
  st = FwpmSubLayerAdd0(g_engine, &sublayer, nullptr);
  if (st != ERROR_SUCCESS && st != FWP_E_ALREADY_EXISTS) {
    ClearFiltersUnlocked();
    return false;
  }

  FWP_BYTE_BLOB* app_id = nullptr;
  st = FwpmGetAppIdFromFileName0(vpn_exe_path.c_str(), &app_id);
  if (st != ERROR_SUCCESS || app_id == nullptr) {
    ClearFiltersUnlocked();
    return false;
  }

  const bool ok = PermitAppId(app_id, 4) && PermitAppId(app_id, 6) &&
                  PermitLoopback(4) && PermitLoopback(6) && BlockAll(4) &&
                  BlockAll(6);
  FwpmFreeMemory0(reinterpret_cast<void**>(&app_id));
  if (!ok) {
    ClearFiltersUnlocked();
    return false;
  }
  g_active = true;
  return true;
}

void Disable() {
  ClearFiltersUnlocked();
}

bool IsActive() {
  return g_active && g_engine != nullptr;
}

}  // namespace kpax_wfp
