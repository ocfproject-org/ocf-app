# SPDX-License-Identifier: Apache-2.0
cmake_minimum_required(VERSION 3.22)
project(ocf_eyes_open_wgl_probe LANGUAGES CXX)
find_package(GLEW CONFIG REQUIRED)
find_package(projectM4 4.1.8 EXACT CONFIG REQUIRED)

add_executable(ocf_eyes_open_wgl_probe wgl_probe.cpp)
target_compile_features(ocf_eyes_open_wgl_probe PRIVATE cxx_std_17)
target_compile_definitions(ocf_eyes_open_wgl_probe PRIVATE NOMINMAX UNICODE _UNICODE)
if(MSVC)
  target_compile_options(ocf_eyes_open_wgl_probe PRIVATE /W4 /WX /EHsc)
endif()
target_link_libraries(ocf_eyes_open_wgl_probe PRIVATE libprojectM::projectM
  GLEW::glew opengl32 gdi32)

install(TARGETS ocf_eyes_open_wgl_probe RUNTIME DESTINATION ".")
install(FILES "$<TARGET_FILE:libprojectM::projectM>" "$<TARGET_FILE:GLEW::glew>"
  DESTINATION ".")
