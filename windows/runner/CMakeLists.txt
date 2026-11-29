cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Resource compiler (VERSIONINFO / ProductName) for X-Plm vs K-Pax.
if(DEFINED ENV{APP_BRAND} AND "$ENV{APP_BRAND}" STREQUAL "xplm")
  set(CMAKE_RC_FLAGS "${CMAKE_RC_FLAGS} /DAPP_BRAND_XPLM")
endif()

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "flutter_window.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "wfp_kill_switch.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})
if(DEFINED ENV{APP_BRAND} AND "$ENV{APP_BRAND}" STREQUAL "xplm")
  target_compile_definitions(${BINARY_NAME} PRIVATE APP_BRAND_XPLM)
endif()


# Add preprocessor definitions for the build version.
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# Disable Windows macros that collide with C++ standard library functions.
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# Add dependency libraries and include directories. Add any application-specific
# dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib" "shell32.lib" "comdlg32.lib" "fwpuclnt.lib" "rpcrt4.lib")
target_compile_options(${BINARY_NAME} PRIVATE /utf-8)
target_link_options(${BINARY_NAME} PRIVATE "/MANIFESTUAC:level='requireAdministrator' uiAccess='false'")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)

add_executable(wfp_watchdog
  "../wfp_service/wfp_watchdog_main.cpp"
)
target_compile_definitions(wfp_watchdog PRIVATE "NOMINMAX")
if(DEFINED ENV{APP_BRAND} AND "$ENV{APP_BRAND}" STREQUAL "xplm")
  target_compile_definitions(wfp_watchdog PRIVATE APP_BRAND_XPLM)
endif()
target_compile_options(wfp_watchdog PRIVATE /utf-8)
target_link_libraries(wfp_watchdog PRIVATE "fwpuclnt.lib" "rpcrt4.lib" "advapi32.lib")
