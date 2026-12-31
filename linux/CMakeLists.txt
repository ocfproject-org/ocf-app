# Project-level configuration.
cmake_minimum_required(VERSION 3.13)
project(runner LANGUAGES CXX)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "ocf_preview")
# The unique GTK application identifier for this application. See:
# https://wiki.gnome.org/HowDoI/ChooseApplicationID
set(APPLICATION_ID "org.ocfproject.ocf.preview")

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(SET CMP0063 NEW)

# Load bundled libraries from the lib/ directory relative to the binary.
set(CMAKE_INSTALL_RPATH "$ORIGIN/lib")

# Root filesystem for cross-building.
if(FLUTTER_TARGET_PLATFORM_SYSROOT)
  set(CMAKE_SYSROOT ${FLUTTER_TARGET_PLATFORM_SYSROOT})
  set(CMAKE_FIND_ROOT_PATH ${CMAKE_SYSROOT})
  set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
  set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
  set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
  set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
endif()

# Define build configuration options.
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE "Debug" CACHE
    STRING "Flutter build mode" FORCE)
  set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
    "Debug" "Profile" "Release")
endif()

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_14)
  target_compile_options(${TARGET} PRIVATE -Wall -Werror)
  target_compile_options(${TARGET} PRIVATE "$<$<NOT:$<CONFIG:Debug>>:-O3>")
  target_compile_definitions(${TARGET} PRIVATE "$<$<NOT:$<CONFIG:Debug>>:NDEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Separate, held detailed desktop WebGL proof; ordinary packages stay unmarked.
include("${CMAKE_CURRENT_SOURCE_DIR}/../native/guided_desktop/assets.cmake")
ocf_guided_desktop_gate("${FLUTTER_MANAGED_DIR}" "github-linux-deb")

# Keep the two halves of the optional Linux build in sync. The ordinary
# release has neither a native renderer nor a Dart entry point.
get_directory_property(OCF_FLUTTER_ENV DIRECTORY ${FLUTTER_MANAGED_DIR}
  DEFINITION FLUTTER_TOOL_ENVIRONMENT)
set(OCF_LINUX_DART_DEFINES "")
foreach(OCF_ENV_ITEM IN LISTS OCF_FLUTTER_ENV)
  if(OCF_ENV_ITEM MATCHES "^DART_DEFINES=(.*)$")
    string(REPLACE "," ";" OCF_LINUX_DART_DEFINES "${CMAKE_MATCH_1}")
  endif()
endforeach()
# OCF_MAIN_PROJECTM_LINUX=true / OCF_LABS_ORIGINAL_MOTION=true
list(FIND OCF_LINUX_DART_DEFINES "T0NGX01BSU5fUFJPSkVDVE1fTElOVVg9dHJ1ZQ==" OCF_DART_EYES_OPEN)
list(FIND OCF_LINUX_DART_DEFINES "T0NGX0xBQlNfT1JJR0lOQUxfTU9USU9OPXRydWU=" OCF_DART_ORIGINAL_MOTION)
# OCF_EXPERIMENTAL_VISUAL_SOURCES=true / OCF_MAIN_PROJECTM_LINUX_ANALYSIS=true
list(FIND OCF_LINUX_DART_DEFINES "T0NGX0VYUEVSSU1FTlRBTF9WSVNVQUxfU09VUkNFUz10cnVl" OCF_DART_EXPERIMENTAL)
list(FIND OCF_LINUX_DART_DEFINES "T0NGX01BSU5fUFJPSkVDVE1fTElOVVhfQU5BTFlTSVM9dHJ1ZQ==" OCF_DART_MEASURED)
if(DEFINED ENV{OCF_LINUX_VISUALIZER_PREFIX})
  if(OCF_DART_EYES_OPEN EQUAL -1 OR OCF_DART_ORIGINAL_MOTION EQUAL -1)
    message(FATAL_ERROR "Linux Eyes Open needs OCF_MAIN_PROJECTM_LINUX=true and OCF_LABS_ORIGINAL_MOTION=true")
  endif()
elseif(NOT OCF_DART_EYES_OPEN EQUAL -1)
  message(FATAL_ERROR "Linux Eyes Open Dart entry point requires OCF_LINUX_VISUALIZER_PREFIX")
endif()
if(NOT OCF_DART_MEASURED EQUAL -1)
  if(NOT DEFINED ENV{OCF_LINUX_VISUALIZER_PREFIX} OR OCF_DART_EXPERIMENTAL EQUAL -1
      OR OCF_DART_EYES_OPEN EQUAL -1)
    message(FATAL_ERROR "Linux measured analysis requires the packaged renderer and explicit experimental sources")
  endif()
endif()


# System-level dependencies.
find_package(PkgConfig REQUIRED)
pkg_check_modules(GTK REQUIRED IMPORTED_TARGET gtk+-3.0)

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)

# Only the install-generated bundle's copy of the executable will launch
# correctly, since the resources must in the right relative locations. To avoid
# people trying to run the unbundled copy, put it in a subdirectory instead of
# the default top-level location.
set_target_properties(${BINARY_NAME}
  PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/intermediates_do_not_run"
)


# Generated plugin build rules, which manage building the plugins and adding
# them to the application.
include(flutter/generated_plugins.cmake)


# === Installation ===
# By default, "installing" just makes a relocatable bundle in the build
# directory.
set(BUILD_BUNDLE_DIR "${PROJECT_BINARY_DIR}/bundle")
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
endif()

# Start with a clean build bundle directory every time.
install(CODE "
  file(REMOVE_RECURSE \"${BUILD_BUNDLE_DIR}/\")
  " COMPONENT Runtime)

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}/lib")

ocf_guided_desktop_install("${INSTALL_BUNDLE_DATA_DIR}")

install(TARGETS ${BINARY_NAME} ocf_reminder_helper RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../android/app/src/main/res/raw/ocf_soft_chime.wav"
  "${CMAKE_CURRENT_SOURCE_DIR}/../android/app/src/main/res/raw/ocf_soft_bell.wav"
  DESTINATION "${CMAKE_INSTALL_PREFIX}/ocf-reminder-tones" COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

foreach(bundled_library ${PLUGIN_BUNDLED_LIBRARIES})
  install(FILES "${bundled_library}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endforeach(bundled_library)

# Copy the native assets provided by the hook/build.dart from all packages.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/linux/")
install(DIRECTORY "${NATIVE_ASSETS_DIR}"
   DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
   COMPONENT Runtime)

# Fully re-copy the assets directory on each build to avoid having stale files
# from a previous install.
set(FLUTTER_ASSET_DIR_NAME "flutter_assets")
install(CODE "
  file(REMOVE_RECURSE \"${INSTALL_BUNDLE_DATA_DIR}/${FLUTTER_ASSET_DIR_NAME}\")
  " COMPONENT Runtime)
install(DIRECTORY "${PROJECT_BUILD_DIR}/${FLUTTER_ASSET_DIR_NAME}"
  DESTINATION "${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)

# Install the AOT library on non-Debug builds only.
if(NOT CMAKE_BUILD_TYPE MATCHES "Debug")
  install(FILES "${AOT_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# Set both options for every configuration so a reused CMake build cannot
# keep an optional native feed when the packaged Dart capability is removed.
set(OCF_LABS_VISUAL_AUDIO OFF)
set(OCF_LABS_CONTINUOUS_ANALYSIS OFF)
if(DEFINED ENV{OCF_LINUX_VISUALIZER_PREFIX})
  set(OCF_LABS_VISUAL_AUDIO ON)
  if(NOT OCF_DART_MEASURED EQUAL -1)
    set(OCF_LABS_CONTINUOUS_ANALYSIS ON)
  endif()
  install(FILES "$ENV{OCF_LINUX_VISUALIZER_PREFIX}/build/src/libprojectM/libprojectM-4.so.4.1.8"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" RENAME "libprojectM-4.so.4"
    COMPONENT Runtime)
endif()
add_subdirectory("../native" "${CMAKE_CURRENT_BINARY_DIR}/ocf-native")
install(TARGETS ocf_engine LIBRARY DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)
