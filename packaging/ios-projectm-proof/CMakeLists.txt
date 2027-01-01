# SPDX-License-Identifier: Apache-2.0
cmake_minimum_required(VERSION 3.21)
project(ocf_ios_projectm_framework VERSION 4.1.8 LANGUAGES C CXX)
string(TOLOWER "${CMAKE_OSX_SYSROOT}" sdk)
if(NOT CMAKE_SYSTEM_NAME STREQUAL "iOS" OR NOT sdk MATCHES "iphonesimulator")
  message(FATAL_ERROR "The candidate ProjectM framework is Simulator-only")
endif()
if(NOT IS_DIRECTORY "${PROJECTM_SOURCE}")
  message(FATAL_ERROR "Verified, patched disposable renderer source required")
endif()
set(BUILD_SHARED_LIBS ON CACHE BOOL "" FORCE)
set(ENABLE_GLES ON CACHE BOOL "" FORCE)
set(ENABLE_SYSTEM_PROJECTM_EVAL OFF CACHE BOOL "" FORCE)
set(ENABLE_PLAYLIST OFF CACHE BOOL "" FORCE)
set(ENABLE_INSTALL OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
add_subdirectory("${PROJECTM_SOURCE}" projectm EXCLUDE_FROM_ALL)
# Keep the renderer separately linkable. This is a feasibility package, not
# a signed Apple distribution/relinkability attestation.
set_target_properties(projectM PROPERTIES
  FRAMEWORK TRUE MACOSX_FRAMEWORK_IDENTIFIER org.ocfproject.projectm
  MACOSX_FRAMEWORK_SHORT_VERSION_STRING "4.1.8"
  MACOSX_FRAMEWORK_BUNDLE_VERSION "4.1.8"
  OUTPUT_NAME projectM VERSION "" SOVERSION ""
  BUILD_WITH_INSTALL_NAME_DIR TRUE INSTALL_NAME_DIR "@rpath")
