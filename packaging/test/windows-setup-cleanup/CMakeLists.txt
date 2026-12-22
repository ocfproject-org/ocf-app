cmake_minimum_required(VERSION 3.14)
project(ocf_setup_cleanup_proof LANGUAGES CXX)
add_executable(setup_cleanup_proof fixture.cpp)
target_compile_features(setup_cleanup_proof PRIVATE cxx_std_17)
