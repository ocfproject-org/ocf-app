# SPDX-License-Identifier: Apache-2.0
# Ordinary packages are renderer-free; require a fresh build tree when the
# isolated qualification mode changes, never leave stale native DLLs.
set(OCF_WINDOWS_PROJECTM_PROOF OFF)
set(OCF_WINDOWS_PROJECTM_PACED_NULL OFF)
set(OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL OFF)
set(OCF_WINDOWS_PROJECTM_MODE "off")
set(OCF_WINDOWS_PROJECTM_DLLS "")
get_directory_property(OCF_FLUTTER_ENV DIRECTORY ${FLUTTER_MANAGED_DIR}
  DEFINITION FLUTTER_TOOL_ENVIRONMENT)
set(OCF_PROOF_DART_DEFINES "")
foreach(item IN LISTS OCF_FLUTTER_ENV)
  if(item MATCHES "^DART_DEFINES=(.*)$")
    set(OCF_PROOF_DART_DEFINES "${CMAKE_MATCH_1}")
  endif()
endforeach()
if(DEFINED ENV{OCF_WINDOWS_PROJECTM_PROOF_PREFIX} AND NOT "$ENV{OCF_WINDOWS_PROJECTM_PROOF_PREFIX}" STREQUAL "")
  set(OCF_WINDOWS_PROJECTM_PROOF ON)
  include("${CMAKE_CURRENT_LIST_DIR}/normalize-prefix.cmake")
  ocf_normalize_windows_projectm_prefix("$ENV{OCF_WINDOWS_PROJECTM_PROOF_PREFIX}" OCF_WINDOWS_PROJECTM_PREFIX)
  if("$ENV{OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL}" STREQUAL "1")
    # Held package lane only. Normal release workflows never admit this mode.
    set(ocf_held_package_lane OFF)
    if(("$ENV{GITHUB_WORKFLOW_REF}" MATCHES "^ocfproject-org/ocf-app/[.]github/workflows/windows-projectm-package-rehearsal[.]yml@refs/pull/[0-9]+/merge$" AND
        "$ENV{GITHUB_HEAD_REF}" STREQUAL "supervisor/windows-projectm-production-rehearsal" AND
        "$ENV{OCF_DESKTOP_LOCALE_VERSION}" STREQUAL "0.1.0-alpha.350" AND
        "$ENV{OCF_DESKTOP_LOCALE_BUILD}" STREQUAL "60001") OR
       ("$ENV{GITHUB_WORKFLOW_REF}" MATCHES "^ocfproject-org/ocf-app/[.]github/workflows/windows-projectm-offline-package-rehearsal[.]yml@refs/pull/[0-9]+/merge$" AND
        "$ENV{GITHUB_HEAD_REF}" STREQUAL "supervisor/windows-renderer-distribution-prerequisites" AND
        "$ENV{OCF_DESKTOP_LOCALE_VERSION}" STREQUAL "0.1.0-alpha.355" AND
        "$ENV{OCF_DESKTOP_LOCALE_BUILD}" STREQUAL "60002"))
      set(ocf_held_package_lane ON)
    endif()
    if(NOT "$ENV{GITHUB_ACTIONS}" STREQUAL "true" OR
       NOT "$ENV{RUNNER_ENVIRONMENT}" STREQUAL "github-hosted" OR
       NOT "$ENV{GITHUB_REPOSITORY}" STREQUAL "ocfproject-org/ocf-app" OR
       NOT "$ENV{GITHUB_EVENT_NAME}" STREQUAL "pull_request" OR
       NOT "$ENV{GITHUB_JOB}" STREQUAL "windows-package-proof" OR
       NOT ocf_held_package_lane)
      message(FATAL_ERROR "Non-paced Windows renderer is held to the isolated package job")
    endif()
    set(OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL ON)
    set(OCF_WINDOWS_PROJECTM_MODE "package")
  else()
    set(OCF_WINDOWS_PROJECTM_PACED_NULL ON)
    set(OCF_WINDOWS_PROJECTM_MODE "paced")
  endif()
  find_package(Python3 REQUIRED COMPONENTS Interpreter)
  execute_process(COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_LIST_DIR}/verify_prefix.py"
    "${OCF_WINDOWS_PROJECTM_PREFIX}" "--dart-defines" "${OCF_PROOF_DART_DEFINES}" "--mode" "${OCF_WINDOWS_PROJECTM_MODE}"
    RESULT_VARIABLE verify_result OUTPUT_VARIABLE proof_digest OUTPUT_STRIP_TRAILING_WHITESPACE)
  if(NOT verify_result EQUAL 0)
    message(FATAL_ERROR "Windows ProjectM candidate native/Dart receipt failed")
  endif()
  message(STATUS "Windows ProjectM candidate-only receipt ${proof_digest}")
  file(GLOB OCF_WINDOWS_PROJECTM_DLLS LIST_DIRECTORIES FALSE "${OCF_WINDOWS_PROJECTM_PREFIX}/bin/*.dll")
else()
  string(REPLACE "," ";" flags "${OCF_PROOF_DART_DEFINES}")
  list(FIND flags "T0NGX1dJTkRPV1NfUFJPSkVDVE1fUFJPT0Y9dHJ1ZQ==" marked)
  list(FIND flags "T0NGX1dJTkRPV1NfUFJPSkVDVE1fQU5BTFlTSVNfUFJPT0Y9dHJ1ZQ==" measured)
  list(FIND flags "T0NGX1dJTkRPV1NfUFJPSkVDVE1fUEFDRURfTlVMTF9QUk9PRj10cnVl" paced)
  list(FIND flags "T0NGX1dJTkRPV1NfUFJPSkVDVE1fUEFDS0FHRV9SRUhFQVJTQUw9dHJ1ZQ==" package)
  if(NOT marked EQUAL -1 OR NOT measured EQUAL -1 OR NOT paced EQUAL -1 OR NOT package EQUAL -1 OR DEFINED ENV{OCF_WINDOWS_PROJECTM_PACKAGE_REHEARSAL})
    message(FATAL_ERROR "Windows ProjectM Dart proof requires exact native prefix")
  endif()
endif()
set(previous_mode "${OCF_WINDOWS_PROJECTM_CONFIGURED_MODE}")
# Existing unmarked/paced CMake trees stored OFF/ON before package qualification.
if(previous_mode STREQUAL "OFF")
  set(previous_mode "off")
elseif(previous_mode STREQUAL "ON")
  set(previous_mode "paced")
endif()
if(DEFINED OCF_WINDOWS_PROJECTM_CONFIGURED_MODE AND
   NOT "${previous_mode}" STREQUAL "${OCF_WINDOWS_PROJECTM_MODE}")
  message(FATAL_ERROR "Use a fresh Windows build directory when changing the proof capability")
endif()
set(OCF_WINDOWS_PROJECTM_CONFIGURED_MODE "${OCF_WINDOWS_PROJECTM_MODE}" CACHE INTERNAL "Candidate-only native mode")
set(OCF_LABS_VISUAL_AUDIO ${OCF_WINDOWS_PROJECTM_PROOF} CACHE BOOL "" FORCE)
set(OCF_LABS_CONTINUOUS_ANALYSIS ${OCF_WINDOWS_PROJECTM_PROOF} CACHE BOOL "" FORCE)

function(ocf_attach_windows_projectm_proof target)
  if(NOT OCF_WINDOWS_PROJECTM_PROOF)
    message(FATAL_ERROR "Native proof not admitted")
  endif()
  add_library(ocf_windows_projectm_bridge STATIC
    "${CMAKE_SOURCE_DIR}/runner/projectm_bridge.cpp"
    "${CMAKE_SOURCE_DIR}/../native/windows_projectm/pack.cpp"
    "${CMAKE_SOURCE_DIR}/../native/windows_projectm/renderer.cpp")
  target_compile_features(ocf_windows_projectm_bridge PRIVATE cxx_std_17)
  target_compile_options(ocf_windows_projectm_bridge PRIVATE /W4 /EHsc /utf-8)
  target_compile_definitions(ocf_windows_projectm_bridge PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN)
  if(OCF_WINDOWS_PROJECTM_PACED_NULL)
    target_compile_definitions(ocf_windows_projectm_bridge PRIVATE OCF_WINDOWS_PROJECTM_PACED_TEST=1)
  endif()
  target_include_directories(ocf_windows_projectm_bridge SYSTEM PRIVATE "${OCF_WINDOWS_PROJECTM_PREFIX}/include")
  # PluginRegistrar's implementation belongs to the plugin wrapper, while
  # the ordinary runner already links its app wrapper/FlutterEngine.
  target_link_libraries(ocf_windows_projectm_bridge PRIVATE flutter flutter_wrapper_plugin
    "${OCF_WINDOWS_PROJECTM_PREFIX}/lib/projectM-4.lib"
    "${OCF_WINDOWS_PROJECTM_PREFIX}/lib/libEGL.lib"
    "${OCF_WINDOWS_PROJECTM_PREFIX}/lib/libGLESv2.lib"
    "${OCF_WINDOWS_PROJECTM_PREFIX}/lib/archive.lib"
    winhttp bcrypt normaliz shell32 ole32 user32 gdi32)
  target_compile_definitions(${target} PRIVATE OCF_WINDOWS_PROJECTM_PROOF=1)
  target_link_libraries(${target} PRIVATE ocf_windows_projectm_bridge)
endfunction()
