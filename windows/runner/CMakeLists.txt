cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "flutter_window.cpp"
  "reminder_channel.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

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
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib" "ole32.lib" "shell32.lib" "uuid.lib" "propsys.lib" "advapi32.lib" "oleaut32.lib")
add_library(ocf_windows_reminder_toasts STATIC "${CMAKE_SOURCE_DIR}/../native/windows_reminders/reminder_toasts.cpp")
target_compile_features(ocf_windows_reminder_toasts PRIVATE cxx_std_20)
target_compile_options(ocf_windows_reminder_toasts PRIVATE /W4 /EHsc /utf-8)
target_compile_definitions(ocf_windows_reminder_toasts PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN)
target_link_libraries(ocf_windows_reminder_toasts PUBLIC windowsapp.lib runtimeobject.lib advapi32.lib)
target_link_libraries(${BINARY_NAME} PRIVATE ocf_windows_reminder_toasts)
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)

include("${CMAKE_SOURCE_DIR}/../native/desktop_locale_evidence.cmake")
ocf_desktop_locale_evidence(${BINARY_NAME} "github-windows-preview" "ocf_preview.exe")


if(OCF_GUIDED_DESKTOP_ENABLED)
  # Explicitly supplied, independently signature-reviewed official SDK package.
  # No auto-restore, network fetch or browser/runtime installation.
  if(NOT DEFINED ENV{OCF_GUIDED_WEBVIEW2_NUPKG} OR NOT DEFINED ENV{OCF_GUIDED_WEBVIEW2_NUPKG_SHA256})
    message(FATAL_ERROR "Desktop guided proof requires reviewed WebView2 SDK archive and SHA256")
  endif()
  if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8 OR NOT CMAKE_GENERATOR_PLATFORM MATCHES "^(x64|X64)$")
    message(FATAL_ERROR "Current desktop guided WebView2 proof stages x64 only")
  endif()
  find_package(Python3 REQUIRED COMPONENTS Interpreter)
  set(webview_sdk "${CMAKE_CURRENT_BINARY_DIR}/guided-webview2-sdk")
  execute_process(COMMAND "${Python3_EXECUTABLE}" "${OCF_GUIDED_ROOT}/packaging/stage-windows-guided-webview2.py"
    "$ENV{OCF_GUIDED_WEBVIEW2_NUPKG}" "$ENV{OCF_GUIDED_WEBVIEW2_NUPKG_SHA256}" "${webview_sdk}"
    RESULT_VARIABLE staged)
  if(NOT staged EQUAL 0)
    message(FATAL_ERROR "Reviewed WebView2 SDK staging failed")
  endif()
  target_compile_features(${BINARY_NAME} PRIVATE cxx_std_20)
  target_compile_definitions(${BINARY_NAME} PRIVATE OCF_DESKTOP_GUIDED_HOST)
  if(OCF_GUIDED_DESKTOP_MODE STREQUAL "proof")
    target_compile_definitions(${BINARY_NAME} PRIVATE OCF_DESKTOP_GUIDED_HOST_PROOF)
  elseif(OCF_GUIDED_DESKTOP_MODE STREQUAL "production")
    target_compile_definitions(${BINARY_NAME} PRIVATE OCF_DESKTOP_GUIDED_HOST_PRODUCTION)
  else()
    message(FATAL_ERROR "Unknown guided desktop host mode")
  endif()
  target_sources(${BINARY_NAME} PRIVATE guided_desktop_host.cpp)
  # The host owns a public PluginRegistrar. Flutter's plugin wrapper supplies
  # its implementation (plugin_registrar.cc); the app wrapper alone does not.
  target_link_libraries(${BINARY_NAME} PRIVATE flutter_wrapper_plugin)
  target_include_directories(${BINARY_NAME} PRIVATE "${webview_sdk}/include")
  target_link_libraries(${BINARY_NAME} PRIVATE
    "${webview_sdk}/lib/WebView2LoaderStatic.lib" bcrypt.lib shlwapi.lib windowscodecs.lib runtimeobject.lib windowsapp.lib version.lib)
  ocf_guided_desktop_assets(${BINARY_NAME})
endif()
