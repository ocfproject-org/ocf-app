# SPDX-License-Identifier: Apache-2.0
# Only the exact three runtime HTML assets admitted in held #589; no source
# kits, alternate meshes, private media or raw zip. An intentional asset update
# must update the reviewed runtime receipt and these exact proof pins.
include_guard(GLOBAL)
get_filename_component(OCF_GUIDED_ROOT "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)

function(ocf_guided_desktop_gate managed_dir)
  get_directory_property(tool_env DIRECTORY "${managed_dir}" DEFINITION FLUTTER_TOOL_ENVIRONMENT)
  set(defines "")
  foreach(item IN LISTS tool_env)
    if(item MATCHES "^DART_DEFINES=(.*)$")
      string(REPLACE "," ";" defines "${CMAKE_MATCH_1}")
    endif()
  endforeach()
  # OCF_DESKTOP_GUIDED_HOST_PROOF=true and OCF_MAIN_GUIDED_VISUALS=true
  list(FIND defines "T0NGX0RFU0tUT1BfR1VJREVEX0hPU1RfUFJPT0Y9dHJ1ZQ==" proof)
  list(FIND defines "T0NGX01BSU5fR1VJREVEX1ZJU1VBTFM9dHJ1ZQ==" main)
  # Distinct normal-distribution mark. Cannot coexist with proof mode.
  list(FIND defines "T0NGX0RFU0tUT1BfR1VJREVEX0hPU1RfUFJPRFVDVElPTj10cnVl" production)
  set(enabled FALSE)
  set(mode "off")
  set(protocol_file "${OCF_GUIDED_ROOT}/native/guided_desktop/protocol.js")
  if(DEFINED ENV{OCF_DESKTOP_GUIDED_PRODUCTION} OR DEFINED ENV{OCF_DESKTOP_GUIDED_HELD_CANDIDATE} OR NOT production EQUAL -1)
    set(held_candidate FALSE)
    if(DEFINED ENV{OCF_DESKTOP_GUIDED_HELD_CANDIDATE})
      if(NOT "$ENV{OCF_DESKTOP_GUIDED_HELD_CANDIDATE}" STREQUAL "1" OR DEFINED ENV{OCF_DESKTOP_GUIDED_PRODUCTION})
        message(FATAL_ERROR "Held guided candidate and production distribution modes must be separate")
      endif()
      set(held_candidate TRUE)
    elseif(NOT "$ENV{OCF_DESKTOP_GUIDED_PRODUCTION}" STREQUAL "1")
      message(FATAL_ERROR "Guided production requires the explicit ordinary installer mode")
    endif()
    if(production EQUAL -1 OR main EQUAL -1 OR NOT proof EQUAL -1 OR
       DEFINED ENV{OCF_DESKTOP_GUIDED_HOST_PROOF})
      message(FATAL_ERROR "Guided production requires distinct native/Dart marks and no proof marker")
    endif()
    # The caller supplies the actual ordinary package channel, not an input
    # selected by an arbitrary environment variable.
    if(NOT ARGC EQUAL 2)
      message(FATAL_ERROR "Guided production requires exact ordinary platform channel")
    endif()
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    set(production_stage "${CMAKE_CURRENT_BINARY_DIR}/ocf-guided-production")
    set(stage_action stage)
    if(held_candidate)
      set(stage_action candidate-stage)
    endif()
    execute_process(COMMAND "${Python3_EXECUTABLE}" "${OCF_GUIDED_ROOT}/packaging/guided-desktop-production.py"
      "${stage_action}" --channel "${ARGV1}" --root "${OCF_GUIDED_ROOT}" --emit-dir "${production_stage}"
      RESULT_VARIABLE admitted)
    if(NOT admitted EQUAL 0)
      message(FATAL_ERROR "Guided production held: exact protected distribution admission not verified")
    endif()
    set(protocol_file "${production_stage}/protocol.js")
    set(OCF_GUIDED_PRODUCTION_STAGE "${production_stage}" PARENT_SCOPE)
    set(enabled TRUE)
    set(mode "production")
  elseif(DEFINED ENV{OCF_DESKTOP_GUIDED_HOST_PROOF} AND "$ENV{OCF_DESKTOP_GUIDED_HOST_PROOF}" STREQUAL "1")
    if(proof EQUAL -1 OR main EQUAL -1)
      message(FATAL_ERROR "Desktop detailed proof needs both Dart feature flags")
    endif()
    set(enabled TRUE)
    set(mode "proof")
  elseif(NOT proof EQUAL -1)
    message(FATAL_ERROR "Desktop detailed Dart proof requires explicit native proof marker")
  endif()
  set(OCF_GUIDED_DESKTOP_ENABLED "${enabled}" PARENT_SCOPE)
  set(OCF_GUIDED_DESKTOP_MODE "${mode}" PARENT_SCOPE)
  set(OCF_GUIDED_PROTOCOL_FILE "${protocol_file}" PARENT_SCOPE)
endfunction()

function(ocf_guided_desktop_assets target)
  set(assets "${OCF_GUIDED_ROOT}/android/app/src/stillwater/assets")
  file(SHA256 "${assets}/stillwater/index.html" model)
  file(SHA256 "${assets}/stillwater-light-box/index.html" box)
  file(SHA256 "${assets}/stillwater-paths/index.html" paths)
  if(NOT model STREQUAL "bce79192db737491b77523112fbd0dfc012daf08c12e7b47591a38f1d126a773" OR
     NOT box STREQUAL "4826431a67106b44db1de0187001afc1f6f6ed42fca7cc8549f390eaa9dbc952" OR
     NOT paths STREQUAL "0ef8fbdf70c0021f4c28a32ed061848efcc1b02af9894229ab06a1b049ba65f4")
    message(FATAL_ERROR "Desktop detailed viewer differs from reviewed runtime pins")
  endif()
  file(SHA256 "${OCF_GUIDED_PROTOCOL_FILE}" protocol)
  file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/guided_assets_manifest.h"
    "#pragma once\n#define OCF_GUIDED_MODEL_SHA \"${model}\"\n#define OCF_GUIDED_BOX_SHA \"${box}\"\n#define OCF_GUIDED_PATHS_SHA \"${paths}\"\n#define OCF_GUIDED_PROTOCOL_SHA \"${protocol}\"\n")
  target_include_directories(${target} PRIVATE "${CMAKE_CURRENT_BINARY_DIR}"
    "${OCF_GUIDED_ROOT}/native/guided_desktop")
  target_sources(${target} PRIVATE "${OCF_GUIDED_ROOT}/native/guided_desktop/protocol.cpp")
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
    "${assets}/stillwater/index.html" "${assets}/stillwater-light-box/index.html"
    "${assets}/stillwater-paths/index.html" "${OCF_GUIDED_ROOT}/native/guided_desktop/protocol.js" "${OCF_GUIDED_PROTOCOL_FILE}")
endfunction()

function(ocf_guided_desktop_install destination)
  set(assets "${OCF_GUIDED_ROOT}/android/app/src/stillwater/assets")
  set(notices "${OCF_GUIDED_ROOT}/docs/third-party")
  # The bundle output location is build-owned app data, not the user's library.
  install(CODE "file(REMOVE_RECURSE \"${destination}/ocf_guided\")" COMPONENT Runtime)
  if(NOT OCF_GUIDED_DESKTOP_ENABLED)
    return()
  endif()
  set(dest "${destination}/ocf_guided")
  install(FILES "${assets}/stillwater/index.html" DESTINATION "${dest}" RENAME stillwater.html COMPONENT Runtime)
  install(FILES "${assets}/stillwater-light-box/index.html" DESTINATION "${dest}" RENAME light-box.html COMPONENT Runtime)
  install(FILES "${assets}/stillwater-paths/index.html" DESTINATION "${dest}" RENAME paths.html COMPONENT Runtime)
  install(FILES "${OCF_GUIDED_PROTOCOL_FILE}" DESTINATION "${dest}" RENAME protocol.js COMPONENT Runtime)
  if(OCF_GUIDED_DESKTOP_MODE STREQUAL "production")
    install(FILES "${OCF_GUIDED_PRODUCTION_STAGE}/admission-summary.json" DESTINATION "${dest}" COMPONENT Runtime)
  endif()
  foreach(scene stillwater stillwater-light-box stillwater-paths)
    install(FILES "${notices}/${scene}/INTEGRATION.md" "${notices}/${scene}/runtime-receipt.json"
      DESTINATION "${dest}/notices/${scene}" COMPONENT Runtime)
  endforeach()
  foreach(scene stillwater-light-box stillwater-paths)
    install(FILES "${notices}/${scene}/OFL-Cormorant.txt" "${notices}/${scene}/OFL-DM-Sans.txt"
      DESTINATION "${dest}/notices/${scene}" COMPONENT Runtime)
  endforeach()
endfunction()
