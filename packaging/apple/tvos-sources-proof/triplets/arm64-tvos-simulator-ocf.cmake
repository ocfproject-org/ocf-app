# SPDX-License-Identifier: Apache-2.0
# Same architecture as iOS but explicitly TVOS platform and appletvsimulator SDK.
set(VCPKG_TARGET_ARCHITECTURE arm64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_CMAKE_SYSTEM_NAME tvOS)
set(VCPKG_OSX_SYSROOT appletvsimulator)
set(VCPKG_OSX_ARCHITECTURES arm64)
set(VCPKG_OSX_DEPLOYMENT_TARGET 17.0)
set(VCPKG_BUILD_TYPE release)
set(VCPKG_CHAINLOAD_TOOLCHAIN_FILE "${CMAKE_CURRENT_LIST_DIR}/tvos-toolchain.cmake")
# ICU/autoconf must cross-compile even on an arm64 Mac host.
set(VCPKG_MAKE_BUILD_TRIPLET "--host=aarch64-apple-darwin20")
