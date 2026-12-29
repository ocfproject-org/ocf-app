cmake_minimum_required(VERSION 3.13)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME}
  "main.cc"
  "my_application.cc"
  "ocf_reminder_route.cc"
  "stall_monitor.cc"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Add preprocessor definitions for the application ID.
add_definitions(-DAPPLICATION_ID="${APPLICATION_ID}")

find_package(Threads REQUIRED)
target_link_libraries(${BINARY_NAME} PRIVATE Threads::Threads)

# Flutter 3.50 can export its private LLVM unwinder (flutter/flutter#196402).
# Inspect the exact engine AFTER flutter_assemble copies it; put GCC unwinding
# first only when the engine leaks _Unwind_* symbols. No environment override.
# Remove this temporary link workaround after the pinned engine incorporates
# flutter/flutter#196451 and the Linux native exception probe passes without it.
set(OCF_UNWIND_LINK_RESPONSE "${CMAKE_CURRENT_BINARY_DIR}/ocf-unwind-link.rsp")
add_custom_target(ocf_unwind_link_options
  COMMAND "${CMAKE_COMMAND}" "-DENGINE=${FLUTTER_LIBRARY}" "-DNM=${CMAKE_NM}"
    "-DOUTPUT=${OCF_UNWIND_LINK_RESPONSE}" -P "${CMAKE_CURRENT_SOURCE_DIR}/linux_unwind_options.cmake"
  BYPRODUCTS "${OCF_UNWIND_LINK_RESPONSE}"
  VERBATIM)
add_dependencies(ocf_unwind_link_options flutter_assemble)
add_dependencies(${BINARY_NAME} ocf_unwind_link_options)
set_property(TARGET ${BINARY_NAME} APPEND PROPERTY LINK_DEPENDS "${OCF_UNWIND_LINK_RESPONSE}")
target_link_options(${BINARY_NAME} PRIVATE "@${OCF_UNWIND_LINK_RESPONSE}")

# Add dependency libraries. Add any application-specific dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter)
target_link_libraries(${BINARY_NAME} PRIVATE PkgConfig::GTK)

target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Native reminder sender runs only when the explicit user timer fires.
add_executable(ocf_reminder_helper "../../native/linux/ocf_reminder_helper.cc")
apply_standard_settings(ocf_reminder_helper)
target_link_libraries(ocf_reminder_helper PRIVATE PkgConfig::GTK)

if(DEFINED ENV{OCF_LINUX_VISUALIZER_PREFIX})
  set(OCF_PM_PREFIX "$ENV{OCF_LINUX_VISUALIZER_PREFIX}")
  target_compile_features(${BINARY_NAME} PRIVATE cxx_std_17)
  target_compile_definitions(${BINARY_NAME} PRIVATE OCF_EYES_OPEN_LINUX)
  pkg_check_modules(OCF_ORIGINAL REQUIRED IMPORTED_TARGET libcurl libarchive)
  target_sources(${BINARY_NAME} PRIVATE ocf_linux_visualizer.cc
    ocf_linux_original_pack.cc ocf_linux_pack_channel.cc)
  target_include_directories(${BINARY_NAME} PRIVATE
    "${OCF_PM_PREFIX}/src/src/api/include" "${OCF_PM_PREFIX}/build/src/api/include")
  target_link_libraries(${BINARY_NAME} PRIVATE
    "${OCF_PM_PREFIX}/build/src/libprojectM/libprojectM-4.so" EGL GLESv2 PkgConfig::OCF_ORIGINAL)
endif()

include("${CMAKE_SOURCE_DIR}/../native/desktop_locale_evidence.cmake")
ocf_desktop_locale_evidence(${BINARY_NAME} "github-linux-deb" "ocf-preview")


if(OCF_GUIDED_DESKTOP_ENABLED)
  # Required system dependency; no network fetch or implicit platform enable.
  pkg_check_modules(OCF_GUIDED_WEBKIT REQUIRED IMPORTED_TARGET "webkit2gtk-4.1>=2.40")
  target_compile_features(${BINARY_NAME} PRIVATE cxx_std_17)
  target_compile_definitions(${BINARY_NAME} PRIVATE OCF_DESKTOP_GUIDED_HOST)
  if(OCF_GUIDED_DESKTOP_MODE STREQUAL "proof")
    target_compile_definitions(${BINARY_NAME} PRIVATE OCF_DESKTOP_GUIDED_HOST_PROOF)
  elseif(OCF_GUIDED_DESKTOP_MODE STREQUAL "production")
    target_compile_definitions(${BINARY_NAME} PRIVATE OCF_DESKTOP_GUIDED_HOST_PRODUCTION)
  else()
    message(FATAL_ERROR "Unknown guided desktop host mode")
  endif()
  target_sources(${BINARY_NAME} PRIVATE ocf_linux_guided_host.cc)
  target_link_libraries(${BINARY_NAME} PRIVATE PkgConfig::OCF_GUIDED_WEBKIT)
  ocf_guided_desktop_assets(${BINARY_NAME})
endif()
