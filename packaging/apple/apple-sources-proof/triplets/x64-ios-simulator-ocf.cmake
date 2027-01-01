# SPDX-License-Identifier: Apache-2.0
# Equivalent to the pinned upstream arm64 iOS simulator triplet with the
# explicitly selected x86_64 simulator architecture.
set(VCPKG_TARGET_ARCHITECTURE x64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_CMAKE_SYSTEM_NAME iOS)
set(VCPKG_OSX_DEPLOYMENT_TARGET 15.0)
set(VCPKG_OSX_SYSROOT iphonesimulator)
set(VCPKG_OSX_ARCHITECTURES x86_64)
set(VCPKG_MAKE_BUILD_TRIPLET "--host=x86_64-apple-darwin20")
if(PORT STREQUAL "curl")
  list(APPEND VCPKG_CMAKE_CONFIGURE_OPTIONS -DCURL_ENABLE_NTLM=ON)
endif()
