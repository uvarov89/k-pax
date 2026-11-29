#include "wfp_kill_switch.h"

#include <windows.h>
#include <fwpmu.h>
#include <initguid.h>

#include <vector>

#pragma comment(lib, "fwpuclnt.lib")
#pragma comment(lib, "rpcrt4.lib")
#pragma comment(lib, "advapi32.lib")

namespace kpax_wfp {
namespace {

#ifdef APP_BRAND_XPLM
constexpr wchar_t kRegPath[] = L"SOFTWARE\\X-Plm\\KillSwitch";
DEFINE_GUID(kProviderGuid,
            0xa7c01b01,
            0x0001,
            0x4b2e,
            0x9f,
            0x01,
            0x57,
            0x46,
            0x50,
            0x58,
            0x50,
            0x01);
DEFINE_GUID(kSublayerGuid,
            0xa7c01b02,
            0x0001,
            0x4b2e,
            0x9f,
            0x01,
            0x57,
            0x46,
            0x50,
            0x58,
            0x50,
            0x02);
#else
constexpr wchar_t kRegPath[] = L"SOFTWARE\\K-Pax\\KillSwitch";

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
#endif
constexpr wchar_t kRegArmed[] = L"Armed";
constexpr wchar_t kRegExe[] = L"ExePath";
constexpr wchar_t kRegHeartbeat[] = L"HeartbeatUtc";

HANDLE g_engine = nullptr;
bool g_active = false;
std::vector<UINT64> g_filter_ids;

bool GuidEqual(const GUID& a, const GUID& b) {
  return InlineIsEqualGUID(a, b) != 0;
}

void SetArmedRegistry(bool armed, const std::wstring& exe) {
  HKEY key = nullptr;
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, kRegPath, 0, nullptr, 0,
                      KEY_SET_VALUE | KEY_WOW64_64KEY, nullptr, &key,
                      nullptr) != ERROR_SUCCESS) {
    return;
  }
  const DWORD arm = armed ? 1u : 0u;
  RegSetValueExW(key, kRegArmed, 0, REG_DWORD,
                 reinterpret_cast<const BYTE*>(&arm), sizeof(arm));
  if (armed && !exe.empty()) {
    RegSetValueExW(key, kRegExe, 0, REG_SZ,
                   reinterpret_cast<const BYTE*>(exe.c_str()),
                   static_cast<DWORD>((exe.size() + 1) * sizeof(wchar_t)));
  }
  if (!armed) {
    RegDeleteValueW(key, kRegExe);
  }
  RegCloseKey(key);
}

bool ReadArmedRegistry(std::wstring* exe_out) {
  HKEY key = nullptr;
  if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, kRegPath, 0,
                    KEY_QUERY_VALUE | KEY_WOW64_64KEY, &key) != ERROR_SUCCESS) {
    return false;
  }
  DWORD arm = 0;
  DWORD size = sizeof(arm);
  DWORD type = 0;
  const LONG st =
      RegQueryValueExW(key, kRegArmed, nullptr, &type,
                       reinterpret_cast<BYTE*>(&arm), &size);
  if (exe_out != nullptr) {
    wchar_t buf[MAX_PATH] = {};
    DWORD bsize = sizeof(buf);
    if (RegQueryValueExW(key, kRegExe, nullptr, &type,
                         reinterpret_cast<BYTE*>(buf), &bsize) == ERROR_SUCCESS) {
      *exe_out = buf;
    }
  }
  RegCloseKey(key);
  return st == ERROR_SUCCESS && arm == 1;
}

void ClearFiltersUnlocked() {
  if (g_engine == nullptr) {
    // Still try to open a short session to delete by provider key.
    HANDLE eng = nullptr;
    if (FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, nullptr, &eng) ==
            ERROR_SUCCESS &&
        eng != nullptr) {
      FwpmSubLayerDeleteByKey0(eng, &kSublayerGuid);
      FwpmProviderDeleteByKey0(eng, &kProviderGuid);
      FwpmEngineClose0(eng);
    }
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

bool EngineHasHealthyFilterSet(HANDLE engine) {
  if (engine == nullptr) return false;
  FWPM_FILTER_ENUM_TEMPLATE0 templ{};
  HANDLE enum_handle = nullptr;
  if (FwpmFilterCreateEnumHandle0(engine, &templ, &enum_handle) !=
          ERROR_SUCCESS ||
      enum_handle == nullptr) {
    return false;
  }
  FWPM_FILTER0** entries = nullptr;
  UINT32 count = 0;
  bool has_block_v4 = false;
  bool has_block_v6 = false;
  bool has_permit = false;
  const DWORD st = FwpmFilterEnum0(engine, enum_handle, 256, &entries, &count);
  if (st == ERROR_SUCCESS && entries != nullptr) {
    for (UINT32 i = 0; i < count; ++i) {
      const FWPM_FILTER0* filter = entries[i];
      if (filter == nullptr || !GuidEqual(filter->subLayerKey, kSublayerGuid)) {
        continue;
      }
      if (filter->action.type == FWP_ACTION_BLOCK) {
        if (GuidEqual(filter->layerKey, FWPM_LAYER_ALE_AUTH_CONNECT_V4)) {
          has_block_v4 = true;
        } else if (GuidEqual(filter->layerKey,
                             FWPM_LAYER_ALE_AUTH_CONNECT_V6)) {
          has_block_v6 = true;
        }
      } else if (filter->action.type == FWP_ACTION_PERMIT) {
        has_permit = true;
      }
    }
  }
  if (entries != nullptr) {
    FwpmFreeMemory0(reinterpret_cast<void**>(&entries));
  }
  FwpmFilterDestroyEnumHandle0(engine, enum_handle);
  return has_block_v4 && has_block_v6 && has_permit;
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
  filter.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
      L"X-Plm allow VPN process"
#else
      L"K-Pax allow VPN process"
#endif
  );
  filter.action.type = FWP_ACTION_PERMIT;
  filter.weight.type = FWP_UINT8;
  filter.weight.uint8 = 15;
  filter.numFilterConditions = 1;
  filter.filterCondition = &cond;
  filter.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT |
                 FWPM_FILTER_FLAG_PERSISTENT;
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
  filter.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
      L"X-Plm allow loopback"
#else
      L"K-Pax allow loopback"
#endif
  );
  filter.action.type = FWP_ACTION_PERMIT;
  filter.weight.type = FWP_UINT8;
  filter.weight.uint8 = 14;
  filter.numFilterConditions = 1;
  filter.filterCondition = &cond;
  filter.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT |
                 FWPM_FILTER_FLAG_PERSISTENT;
  return AddFilter(filter);
}

bool BlockAll(UINT16 layer) {
  FWPM_FILTER0 filter{};
  filter.layerKey = layer == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                               : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
  filter.subLayerKey = kSublayerGuid;
  filter.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
      L"X-Plm block outbound"
#else
      L"K-Pax block outbound"
#endif
  );
  filter.action.type = FWP_ACTION_BLOCK;
  filter.weight.type = FWP_UINT8;
  filter.weight.uint8 = 1;
  filter.numFilterConditions = 0;
  filter.filterCondition = nullptr;
  filter.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT |
                 FWPM_FILTER_FLAG_PERSISTENT;
  return AddFilter(filter);
}

std::wstring CurrentProcessPath() {
  wchar_t buf[MAX_PATH] = {};
  const DWORD n = GetModuleFileNameW(nullptr, buf, MAX_PATH);
  if (n == 0 || n >= MAX_PATH) return L"";
  return buf;
}

bool InstallFiltersForExe(const std::wstring& vpn_exe_path) {
  if (vpn_exe_path.empty()) return false;

  // Close any previous local engine handle before opening a transactional one.
  if (g_engine != nullptr) {
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
  }
  g_filter_ids.clear();
  g_active = false;

  DWORD st = FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, nullptr,
                             &g_engine);
  if (st != ERROR_SUCCESS || g_engine == nullptr) {
    g_engine = nullptr;
    return false;
  }

  // Atomic replace: abort rolls back provider/filter adds so we never leave a
  // BLOCK-without-permit window visible to the stack.
  st = FwpmTransactionBegin0(g_engine, 0);
  if (st != ERROR_SUCCESS) {
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
    return false;
  }

  // Remove prior brand-scoped filters inside the same transaction.
  FwpmSubLayerDeleteByKey0(g_engine, &kSublayerGuid);
  FwpmProviderDeleteByKey0(g_engine, &kProviderGuid);

  FWPM_PROVIDER0 provider{};
  provider.providerKey = kProviderGuid;
  provider.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
      L"X-Plm WFP provider"
#else
      L"K-Pax WFP provider"
#endif
  );
  provider.flags = FWPM_PROVIDER_FLAG_PERSISTENT;
  st = FwpmProviderAdd0(g_engine, &provider, nullptr);
  if (st != ERROR_SUCCESS && st != FWP_E_ALREADY_EXISTS) {
    FwpmTransactionAbort0(g_engine);
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
    return false;
  }

  FWPM_SUBLAYER0 sublayer{};
  sublayer.subLayerKey = kSublayerGuid;
  sublayer.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
      L"X-Plm kill switch"
#else
      L"K-Pax kill switch"
#endif
  );
  sublayer.providerKey = const_cast<GUID*>(&kProviderGuid);
  sublayer.flags = FWPM_SUBLAYER_FLAG_PERSISTENT;
  sublayer.weight = 0x200;
  st = FwpmSubLayerAdd0(g_engine, &sublayer, nullptr);
  if (st != ERROR_SUCCESS && st != FWP_E_ALREADY_EXISTS) {
    FwpmTransactionAbort0(g_engine);
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
    return false;
  }

  FWP_BYTE_BLOB* vpn_app_id = nullptr;
  st = FwpmGetAppIdFromFileName0(vpn_exe_path.c_str(), &vpn_app_id);
  if (st != ERROR_SUCCESS || vpn_app_id == nullptr) {
    FwpmTransactionAbort0(g_engine);
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
    return false;
  }

  // Permit VPN transport (sing-box) AND the UI process so SoftProbe / updates
  // that leave the Flutter process are not blackholed while KS is armed.
  const std::wstring ui_path = CurrentProcessPath();
  FWP_BYTE_BLOB* ui_app_id = nullptr;
  if (!ui_path.empty() && ui_path != vpn_exe_path) {
    FwpmGetAppIdFromFileName0(ui_path.c_str(), &ui_app_id);
  }

  bool ok = PermitAppId(vpn_app_id, 4) && PermitAppId(vpn_app_id, 6);
  if (ok && ui_app_id != nullptr) {
    ok = PermitAppId(ui_app_id, 4) && PermitAppId(ui_app_id, 6);
  }
  ok = ok && PermitLoopback(4) && PermitLoopback(6) && BlockAll(4) &&
       BlockAll(6);

  FwpmFreeMemory0(reinterpret_cast<void**>(&vpn_app_id));
  if (ui_app_id != nullptr) {
    FwpmFreeMemory0(reinterpret_cast<void**>(&ui_app_id));
  }

  if (!ok) {
    FwpmTransactionAbort0(g_engine);
    g_filter_ids.clear();
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
    return false;
  }

  st = FwpmTransactionCommit0(g_engine);
  if (st != ERROR_SUCCESS) {
    FwpmTransactionAbort0(g_engine);
    g_filter_ids.clear();
    FwpmEngineClose0(g_engine);
    g_engine = nullptr;
    return false;
  }

  // Keep engine handle open while process lives; filters are persistent so
  // they remain after process exit / crash (fail-closed).
  g_active = true;
  return true;
}

}  // namespace

bool Enable(const std::wstring& vpn_exe_path) {
  if (!InstallFiltersForExe(vpn_exe_path)) {
    SetArmedRegistry(false, L"");
    return false;
  }
  SetArmedRegistry(true, vpn_exe_path);
  TouchHeartbeat();
  return true;
}

void Disable() {
  ClearFiltersUnlocked();
  SetArmedRegistry(false, L"");
}

bool IsActive() {
  if (g_active && g_engine != nullptr) {
    return EngineHasHealthyFilterSet(g_engine);
  }
  if (!ReadArmedRegistry(nullptr)) return false;
  return FilterSetHealthy();
}

bool FilterSetHealthy() {
  HANDLE engine = nullptr;
  if (FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, nullptr, &engine) !=
          ERROR_SUCCESS ||
      engine == nullptr) {
    return false;
  }
  const bool healthy = EngineHasHealthyFilterSet(engine);
  FwpmEngineClose0(engine);
  return healthy;
}

void UninstallCleanup() {
  ClearFiltersUnlocked();
  SetArmedRegistry(false, L"");
  RegDeleteTreeW(HKEY_LOCAL_MACHINE, kRegPath);
}

void TouchHeartbeat() {
  HKEY key = nullptr;
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, kRegPath, 0, nullptr, 0,
                      KEY_SET_VALUE | KEY_WOW64_64KEY, nullptr, &key,
                      nullptr) != ERROR_SUCCESS) {
    return;
  }
  FILETIME ft{};
  GetSystemTimeAsFileTime(&ft);
  ULARGE_INTEGER uli{};
  uli.LowPart = ft.dwLowDateTime;
  uli.HighPart = ft.dwHighDateTime;
  const unsigned long long utc = uli.QuadPart;
  RegSetValueExW(key, kRegHeartbeat, 0, REG_QWORD,
                 reinterpret_cast<const BYTE*>(&utc), sizeof(utc));
  RegCloseKey(key);
}

}  // namespace kpax_wfp
