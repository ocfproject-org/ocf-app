# SPDX-License-Identifier: Apache-2.0
cmake_minimum_required(VERSION 3.21)
project(ocf_macos_projectm_probe VERSION 4.1.8 LANGUAGES C CXX)
if(NOT APPLE OR NOT CMAKE_SYSTEM_NAME STREQUAL "Darwin" OR
   NOT IS_DIRECTORY "${PROJECTM_SOURCE}")
  message(FATAL_ERROR "macOS and verified pinned projectM source only")
endif()
set(BUILD_SHARED_LIBS ON CACHE BOOL "" FORCE)
set(ENABLE_GLES OFF CACHE BOOL "" FORCE)
set(ENABLE_SYSTEM_PROJECTM_EVAL OFF CACHE BOOL "" FORCE)
set(ENABLE_PLAYLIST OFF CACHE BOOL "" FORCE)
set(ENABLE_INSTALL OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
add_subdirectory("${PROJECTM_SOURCE}" projectm EXCLUDE_FROM_ALL)
add_executable(ocf_macos_projectm_probe probe.cpp)
target_compile_features(ocf_macos_projectm_probe PRIVATE cxx_std_17)
target_compile_definitions(ocf_macos_projectm_probe PRIVATE GL_SILENCE_DEPRECATION)
target_link_libraries(ocf_macos_projectm_probe PRIVATE libprojectM::projectM
  "-framework OpenGL" "-framework CoreFoundation")
