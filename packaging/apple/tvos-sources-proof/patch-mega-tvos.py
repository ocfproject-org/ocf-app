#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Narrow platform adaptation of exact upstream MEGA SDK for tvOS.

No network, credentials, provider API or media. Apply only to an owned exact
checkout; --check verifies the pinned preimages without modifying them.
"""
import argparse
import hashlib
from pathlib import Path
import subprocess

SHA="c9b4bb1648595a27a566f0854694332bca58dd78"
PATCHES={
    "src/osx/osxutils.mm":[("#elif TARGET_OS_IOS\n#include <Foundation/Foundation.h>","#elif TARGET_OS_IOS || TARGET_OS_TV\n#include <Foundation/Foundation.h>",1),
        ("#if TARGET_OS_IPHONE\nstd::optional<std::int64_t> availableDiskSpaceForImportantUsage",
         "// Important-usage capacity is not available on tvOS.\n#if TARGET_OS_IPHONE && !TARGET_OS_TV\nstd::optional<std::int64_t> availableDiskSpaceForImportantUsage",1)],
    "include/mega/osx/osxutils.h":[("#if TARGET_OS_IPHONE\n// Queries Foundation",
        "#if TARGET_OS_IPHONE && !TARGET_OS_TV\n// Queries Foundation",1)],
    "src/osx/fs.cpp":[("#ifndef USE_IOS", "#if !defined(USE_IOS) && !TARGET_OS_TV",2),
        ("#if TARGET_OS_IPHONE\n    if (FileSystemAccess::usePlatformAvailableDiskSpaceQuery())",
         "// tvOS uses the existing POSIX capacity query, not the unavailable Foundation key.\n#if TARGET_OS_IPHONE && !TARGET_OS_TV\n    if (FileSystemAccess::usePlatformAvailableDiskSpaceQuery())",1)],
    "include/mega/osx/megafs.h":[("#include <CoreServices/CoreServices.h>","#include <TargetConditionals.h>\n#if TARGET_OS_TV\n#include <CoreFoundation/CoreFoundation.h>\n#include <dispatch/dispatch.h>\n#else\n#include <CoreServices/CoreServices.h>\n#endif",1)],
    "cmake/modules/sdklib_target.cmake":[('''target_sources(SDKlib
    PRIVATE
    ${SDKLIB_HEADERS}''','''# tvOS does not provide fork/exec. The only SDK Process consumer is
# the optional isolated graphics worker; public-folder transport does
# not use it. Do not compile desktop subprocess support in this target.
if(CMAKE_SYSTEM_NAME STREQUAL "tvOS")
    if(ENABLE_ISOLATED_GFX OR ENABLE_SDKLIB_EXAMPLES OR ENABLE_SDKLIB_TESTS OR WITH_FUSE)
        message(FATAL_ERROR "Subprocess-dependent MEGA features must remain disabled on tvOS")
    endif()
    list(REMOVE_ITEM SDKLIB_SOURCES src/process.cpp)
endif()

target_sources(SDKlib
    PRIVATE
    ${SDKLIB_HEADERS}''',1),('''    if(APPLE)
        target_link_libraries(SDKlib PRIVATE
            "-framework CoreServices"
            "-framework Cocoa"
            "-framework SystemConfiguration"
            "-framework DiskArbitration"
            "-framework CoreFoundation"
        )
    endif()''','''    if(CMAKE_SYSTEM_NAME STREQUAL "tvOS")
        # Folder-only tvOS path: no desktop disk/network UI or thumbnail provider.
        target_link_libraries(SDKlib PRIVATE
            "-framework Foundation"
            "-framework CoreFoundation"
            "-framework Security"
        )
    elseif(APPLE)
        target_link_libraries(SDKlib PRIVATE
            "-framework CoreServices"
            "-framework Cocoa"
            "-framework SystemConfiguration"
            "-framework DiskArbitration"
            "-framework CoreFoundation"
        )
    endif()''',1)],
}

def digest(data):return hashlib.sha256(data).hexdigest()

def run(root,check):
    assert subprocess.check_output(["git","-C",str(root),"rev-parse","HEAD"],text=True).strip()==SHA,"wrong SDK commit"
    assert not subprocess.check_output(["git","-C",str(root),"status","--porcelain"],text=True),"SDK checkout not pristine"
    for relative,changes in PATCHES.items():
        path=root/relative;before=path.read_bytes();data=before
        # Compare actual file to exact Git object; preserve notices and line endings.
        assert before==subprocess.check_output(["git","-C",str(root),"show",f"{SHA}:{relative}"]),f"unexpected SDK preimage {relative}"
        newline=b"\r\n" if b"\r\n" in data else b"\n"
        for source,target,count in changes:
            old=newline.join(source.encode().split(b"\n"));new=newline.join(target.encode().split(b"\n"))
            assert data.count(old)==count,f"unexpected SDK patch context {relative}"
            data=data.replace(old,new)
        print(relative,digest(before),digest(data))
        if not check:path.write_bytes(data)

if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("sdk",type=Path);p.add_argument("--check",action="store_true");a=p.parse_args();run(a.sdk,a.check)
