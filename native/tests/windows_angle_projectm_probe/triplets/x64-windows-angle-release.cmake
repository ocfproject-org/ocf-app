# SPDX-License-Identifier: Apache-2.0
# Build the pinned ANGLE dependencies once in Release; no machine changes.
set(VCPKG_TARGET_ARCHITECTURE x64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE dynamic)
set(VCPKG_BUILD_TYPE release)
