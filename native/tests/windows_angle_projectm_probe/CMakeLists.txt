# SPDX-License-Identifier: Apache-2.0
cmake_minimum_required(VERSION 3.21)
project(ocf_windows_angle_projectm_probe LANGUAGES C CXX)
if(NOT WIN32 OR NOT IS_DIRECTORY "${PROJECTM_SOURCE}")
  message(FATAL_ERROR "Windows and exact verified upstream ProjectM only")
endif()
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(ENABLE_GLES ON CACHE BOOL "" FORCE)
set(ENABLE_SYSTEM_PROJECTM_EVAL OFF CACHE BOOL "" FORCE)
set(ENABLE_PLAYLIST OFF CACHE BOOL "" FORCE)
set(ENABLE_INSTALL OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
find_package(unofficial-angle CONFIG REQUIRED)
# The pinned vcpkg ANGLE export declares no public include directory.
# Only admit headers installed from this exact manifest and triplet.
set(OCF_ANGLE_INCLUDE "${CMAKE_BINARY_DIR}/vcpkg_installed/${VCPKG_TARGET_TRIPLET}/include")
foreach(header GLES3/gl3.h EGL/egl.h EGL/eglext.h EGL/eglext_angle.h)
  if(NOT EXISTS "${OCF_ANGLE_INCLUDE}/${header}")
    message(FATAL_ERROR "Pinned ANGLE/registry header missing: ${header}")
  endif()
endforeach()
include_directories(SYSTEM "${OCF_ANGLE_INCLUDE}")
add_subdirectory("${PROJECTM_SOURCE}" projectm EXCLUDE_FROM_ALL)
add_executable(ocf_windows_angle_projectm_probe probe.cpp)
target_compile_features(ocf_windows_angle_projectm_probe PRIVATE cxx_std_17)
target_compile_definitions(ocf_windows_angle_projectm_probe PRIVATE
  PROJECTM_STATIC_DEFINE NOMINMAX WIN32_LEAN_AND_MEAN)
target_link_libraries(ocf_windows_angle_projectm_probe PRIVATE libprojectM::projectM
  unofficial::angle::libEGL unofficial::angle::libGLESv2)
