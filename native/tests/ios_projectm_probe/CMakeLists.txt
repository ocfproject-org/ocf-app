# SPDX-License-Identifier: Apache-2.0
cmake_minimum_required(VERSION 3.21)
project(ocf_ios_projectm_probe LANGUAGES C CXX OBJCXX)
string(TOLOWER "${CMAKE_OSX_SYSROOT}" probe_sdk)
if(NOT CMAKE_SYSTEM_NAME STREQUAL "iOS" OR NOT probe_sdk MATCHES "iphonesimulator")
  message(FATAL_ERROR "This disposable proof targets only an iOS simulator")
endif()
if(NOT IS_DIRECTORY "${PROJECTM_SOURCE}")
  message(FATAL_ERROR "Verified projectM source is required")
endif()
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(ENABLE_GLES ON CACHE BOOL "" FORCE)
set(ENABLE_SYSTEM_PROJECTM_EVAL OFF CACHE BOOL "" FORCE)
set(ENABLE_PLAYLIST OFF CACHE BOOL "" FORCE)
set(ENABLE_INSTALL OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
add_subdirectory("${PROJECTM_SOURCE}" projectm EXCLUDE_FROM_ALL)
add_executable(ocf_ios_projectm_probe MACOSX_BUNDLE probe.mm)
target_compile_features(ocf_ios_projectm_probe PRIVATE cxx_std_17)
set_target_properties(ocf_ios_projectm_probe PROPERTIES
  MACOSX_BUNDLE_GUI_IDENTIFIER "org.ocfproject.visualizer-native-probe"
  MACOSX_BUNDLE_BUNDLE_NAME "OCF ProjectM Native Probe"
  MACOSX_BUNDLE_SHORT_VERSION_STRING "1.0"
  MACOSX_BUNDLE_BUNDLE_VERSION "1")
target_compile_options(ocf_ios_projectm_probe PRIVATE -fobjc-arc -Wno-deprecated-declarations)
target_compile_definitions(ocf_ios_projectm_probe PRIVATE PROJECTM_STATIC_DEFINE GL_SILENCE_DEPRECATION)
target_link_libraries(ocf_ios_projectm_probe PRIVATE libprojectM::projectM
  "-framework Foundation" "-framework UIKit" "-framework OpenGLES")
