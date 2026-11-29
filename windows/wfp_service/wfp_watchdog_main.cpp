// K-Pax / X-Plm WFP kill-switch watchdog service.
// Independent of the Flutter UI process: if Armed=1 in HKLM and filters were
// dropped, re-apply them. Explicit disarm / uninstall clears Armed.
//
// Build (from Developer PowerShell):
//   cl /EHsc /O2 wfp_watchdog_main.cpp /link fwpuclnt.lib rpcrt4.lib advapi32.lib
// Install (elevated): sc create <Brand>WfpWatchdog binPath= "C:\...\wfp_watchdog.exe" start= auto
//
// This file is compiled into a separate binary; not linked into the Flutter runner.

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <fwpmu.h>
#include <initguid.h>

#include <string>

#pragma comment(lib, "fwpuclnt.lib")
#pragma comment(lib, "rpcrt4.lib")
#pragma comment(lib, "advapi32.lib")

namespace {

SERVICE_STATUS_HANDLE g_status_handle = nullptr;
SERVICE_STATUS g_status{};
HANDLE g_stop_event = nullptr;

#ifdef APP_BRAND_XPLM
DEFINE_GUID(kProviderGuid,
            0xa7c01b01, 0x0001, 0x4b2e, 0x9f, 0x01, 0x57, 0x46, 0x50, 0x58, 0x50,
            0x01);
DEFINE_GUID(kSublayerGuid,
            0xa7c01b02, 0x0001, 0x4b2e, 0x9f, 0x01, 0x57, 0x46, 0x50, 0x58, 0x50,
            0x02);
constexpr wchar_t kRegPath[] = L"SOFTWARE\\X-Plm\\KillSwitch";
constexpr wchar_t kServiceName[] = L"XPlmWfpWatchdog";
#else
DEFINE_GUID(kProviderGuid,
            0xa7c01a01, 0x0001, 0x4b2e, 0x9f, 0x01, 0x57, 0x46, 0x50, 0x4b, 0x53,
            0x01);
DEFINE_GUID(kSublayerGuid,
            0xa7c01a02, 0x0001, 0x4b2e, 0x9f, 0x01, 0x57, 0x46, 0x50, 0x4b, 0x53,
            0x02);
constexpr wchar_t kRegPath[] = L"SOFTWARE\\K-Pax\\KillSwitch";
constexpr wchar_t kServiceName[] = L"KpaxWfpWatchdog";
#endif

bool ReadArmed(std::wstring* exe) {
  HKEY key = nullptr;
  if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, kRegPath, 0,
                    KEY_QUERY_VALUE | KEY_WOW64_64KEY, &key) != ERROR_SUCCESS) {
    return false;
  }
  DWORD arm = 0, size = sizeof(arm), type = 0;
  const bool ok =
      RegQueryValueExW(key, L"Armed", nullptr, &type,
                       reinterpret_cast<BYTE*>(&arm), &size) == ERROR_SUCCESS &&
      arm == 1;
  if (ok && exe != nullptr) {
    wchar_t buf[MAX_PATH] = {};
    DWORD bsize = sizeof(buf);
    if (RegQueryValueExW(key, L"ExePath", nullptr, &type,
                         reinterpret_cast<BYTE*>(buf), &bsize) == ERROR_SUCCESS) {
      *exe = buf;
    }
  }
  RegCloseKey(key);
  return ok;
}

bool GuidEqual(const GUID& a, const GUID& b) {
  return InlineIsEqualGUID(a, b) != 0;
}

bool HealthyFilterSet(HANDLE engine) {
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

void ClearExisting(HANDLE engine) {
  if (engine == nullptr) return;
  FwpmSubLayerDeleteByKey0(engine, &kSublayerGuid);
  FwpmProviderDeleteByKey0(engine, &kProviderGuid);
}

bool Reassert(const std::wstring& exe) {
  if (exe.empty()) return false;
  HANDLE engine = nullptr;
  if (FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, nullptr, &engine) !=
          ERROR_SUCCESS ||
      engine == nullptr) {
    return false;
  }
  if (HealthyFilterSet(engine)) {
    FwpmEngineClose0(engine);
    return true;
  }
  // Atomic reassert: delete + recreate inside one WFP transaction so we never
  // publish BLOCK without matching transport permits.
  if (FwpmTransactionBegin0(engine, 0) != ERROR_SUCCESS) {
    FwpmEngineClose0(engine);
    return false;
  }
  ClearExisting(engine);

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
  FwpmProviderAdd0(engine, &provider, nullptr);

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
  FwpmSubLayerAdd0(engine, &sublayer, nullptr);

  FWP_BYTE_BLOB* app_id = nullptr;
  if (FwpmGetAppIdFromFileName0(exe.c_str(), &app_id) != ERROR_SUCCESS ||
      app_id == nullptr) {
    FwpmTransactionAbort0(engine);
    FwpmEngineClose0(engine);
    return false;
  }

  // Permit sibling UI binary next to sing-box.exe (brand-specific name).
  std::wstring ui_exe;
  const size_t slash = exe.find_last_of(L"\\/");
  if (slash != std::wstring::npos) {
#ifdef APP_BRAND_XPLM
    ui_exe = exe.substr(0, slash + 1) + L"XPlm.exe";
#else
    ui_exe = exe.substr(0, slash + 1) + L"KPax.exe";
#endif
  }
  FWP_BYTE_BLOB* ui_id = nullptr;
  if (!ui_exe.empty() && ui_exe != exe) {
    FwpmGetAppIdFromFileName0(ui_exe.c_str(), &ui_id);
  }

  auto add_permit_app = [&](FWP_BYTE_BLOB* id, UINT16 v) {
    if (id == nullptr) return false;
    FWPM_FILTER0 f{};
    FWPM_FILTER_CONDITION0 c{};
    c.fieldKey = FWPM_CONDITION_ALE_APP_ID;
    c.matchType = FWP_MATCH_EQUAL;
    c.conditionValue.type = FWP_BYTE_BLOB_TYPE;
    c.conditionValue.byteBlob = id;
    f.layerKey = v == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                        : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
    f.subLayerKey = kSublayerGuid;
    f.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
        L"X-Plm allow VPN process"
#else
        L"K-Pax allow VPN process"
#endif
    );
    f.action.type = FWP_ACTION_PERMIT;
    f.weight.type = FWP_UINT8;
    f.weight.uint8 = 15;
    f.numFilterConditions = 1;
    f.filterCondition = &c;
    f.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT | FWPM_FILTER_FLAG_PERSISTENT;
    UINT64 fid = 0;
    return FwpmFilterAdd0(engine, &f, nullptr, &fid) == ERROR_SUCCESS;
  };
  auto add_loopback = [&](UINT16 v) {
    FWPM_FILTER0 f{};
    FWPM_FILTER_CONDITION0 c{};
    c.fieldKey = FWPM_CONDITION_FLAGS;
    c.matchType = FWP_MATCH_FLAGS_ALL_SET;
    c.conditionValue.type = FWP_UINT32;
    c.conditionValue.uint32 = FWP_CONDITION_FLAG_IS_LOOPBACK;
    f.layerKey = v == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                        : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
    f.subLayerKey = kSublayerGuid;
    f.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
        L"X-Plm allow loopback"
#else
        L"K-Pax allow loopback"
#endif
    );
    f.action.type = FWP_ACTION_PERMIT;
    f.weight.type = FWP_UINT8;
    f.weight.uint8 = 14;
    f.numFilterConditions = 1;
    f.filterCondition = &c;
    f.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT | FWPM_FILTER_FLAG_PERSISTENT;
    UINT64 id = 0;
    return FwpmFilterAdd0(engine, &f, nullptr, &id) == ERROR_SUCCESS;
  };
  auto add_block = [&](UINT16 v) {
    FWPM_FILTER0 f{};
    f.layerKey = v == 4 ? FWPM_LAYER_ALE_AUTH_CONNECT_V4
                        : FWPM_LAYER_ALE_AUTH_CONNECT_V6;
    f.subLayerKey = kSublayerGuid;
    f.displayData.name = const_cast<wchar_t*>(
#ifdef APP_BRAND_XPLM
        L"X-Plm block outbound"
#else
        L"K-Pax block outbound"
#endif
    );
    f.action.type = FWP_ACTION_BLOCK;
    f.weight.type = FWP_UINT8;
    f.weight.uint8 = 1;
    f.flags = FWPM_FILTER_FLAG_CLEAR_ACTION_RIGHT | FWPM_FILTER_FLAG_PERSISTENT;
    UINT64 id = 0;
    return FwpmFilterAdd0(engine, &f, nullptr, &id) == ERROR_SUCCESS;
  };

  bool ok = add_permit_app(app_id, 4) && add_permit_app(app_id, 6);
  if (ok && ui_id != nullptr) {
    ok = add_permit_app(ui_id, 4) && add_permit_app(ui_id, 6);
  }
  ok = ok && add_loopback(4) && add_loopback(6) && add_block(4) && add_block(6);
  FwpmFreeMemory0(reinterpret_cast<void**>(&app_id));
  if (ui_id != nullptr) {
    FwpmFreeMemory0(reinterpret_cast<void**>(&ui_id));
  }
  if (!ok) {
    FwpmTransactionAbort0(engine);
    FwpmEngineClose0(engine);
    return false;
  }
  if (FwpmTransactionCommit0(engine) != ERROR_SUCCESS) {
    FwpmTransactionAbort0(engine);
    FwpmEngineClose0(engine);
    return false;
  }
  FwpmEngineClose0(engine);
  return true;
}

void Report(DWORD state, DWORD exit_code = NO_ERROR) {
  g_status.dwCurrentState = state;
  g_status.dwWin32ExitCode = exit_code;
  g_status.dwControlsAccepted = SERVICE_ACCEPT_STOP | SERVICE_ACCEPT_SHUTDOWN;
  g_status.dwServiceType = SERVICE_WIN32_OWN_PROCESS;
  SetServiceStatus(g_status_handle, &g_status);
}

DWORD WINAPI Ctrl(DWORD ctrl, DWORD, LPVOID, LPVOID) {
  if (ctrl == SERVICE_CONTROL_STOP || ctrl == SERVICE_CONTROL_SHUTDOWN) {
    Report(SERVICE_STOP_PENDING);
    SetEvent(g_stop_event);
    return NO_ERROR;
  }
  return ERROR_CALL_NOT_IMPLEMENTED;
}

void WINAPI ServiceMain(DWORD, LPWSTR*) {
  g_status_handle = RegisterServiceCtrlHandlerExW(kServiceName, Ctrl, nullptr);
  if (g_status_handle == nullptr) return;
  g_stop_event = CreateEventW(nullptr, TRUE, FALSE, nullptr);
  Report(SERVICE_RUNNING);

  while (WaitForSingleObject(g_stop_event, 5000) == WAIT_TIMEOUT) {
    std::wstring exe;
    if (ReadArmed(&exe)) {
      Reassert(exe);
    }
  }
  Report(SERVICE_STOPPED);
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  if (argc >= 2 && wcscmp(argv[1], L"--uninstall-cleanup") == 0) {
    // Clear persistent filters + registry (used by Inno Setup uninstall).
    HANDLE engine = nullptr;
    if (FwpmEngineOpen0(nullptr, RPC_C_AUTHN_WINNT, nullptr, nullptr, &engine) ==
            ERROR_SUCCESS &&
        engine != nullptr) {
      FwpmSubLayerDeleteByKey0(engine, &kSublayerGuid);
      FwpmProviderDeleteByKey0(engine, &kProviderGuid);
      FwpmEngineClose0(engine);
    }
    RegDeleteTreeW(HKEY_LOCAL_MACHINE, kRegPath);
    return 0;
  }

  SERVICE_TABLE_ENTRYW table[] = {
      {const_cast<LPWSTR>(kServiceName), ServiceMain},
      {nullptr, nullptr},
  };
  if (!StartServiceCtrlDispatcherW(table)) {
    // Console dry-run: one reassert cycle.
    std::wstring exe;
    if (ReadArmed(&exe)) {
      return Reassert(exe) ? 0 : 1;
    }
    return 0;
  }
  return 0;
}
