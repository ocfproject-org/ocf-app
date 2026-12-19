cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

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
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

set(OCF_WINDOWS_EYES_OPEN_DEFAULT OFF)
if("$ENV{OCF_MAIN_PROJECTM_WINDOWS}" STREQUAL "1")
  set(OCF_WINDOWS_EYES_OPEN_DEFAULT ON)
endif()
option(OCF_MAIN_PROJECTM_WINDOWS "Stage private Windows Eyes Open renderer"
  ${OCF_WINDOWS_EYES_OPEN_DEFAULT})
if(OCF_MAIN_PROJECTM_WINDOWS)
  find_package(GLEW CONFIG REQUIRED)
  find_package(projectM4 4.1.8 EXACT CONFIG REQUIRED)
  if(NOT TARGET GLEW::glew)
    message(FATAL_ERROR "Windows Eyes Open requires the shared GLEW target")
  endif()
  target_sources(${BINARY_NAME} PRIVATE
    eyes_open_windows.cpp eyes_open_motion_choice_channel.cpp)
  target_compile_definitions(${BINARY_NAME} PRIVATE OCF_MAIN_PROJECTM_WINDOWS)
  # The runner wrapper omits plugin_registrar.cc; Eyes Open registers a texture.
  target_link_libraries(${BINARY_NAME} PRIVATE
    flutter_wrapper_plugin libprojectM::projectM GLEW::glew opengl32 gdi32 advapi32)
  install(FILES "$<TARGET_FILE:libprojectM::projectM>" "$<TARGET_FILE:GLEW::glew>"
    DESTINATION "." COMPONENT Runtime)
endif()

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)
