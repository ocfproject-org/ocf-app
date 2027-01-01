#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Pinned official SDK public-iOS framework adaptation. No provider behavior changed."""
import argparse,hashlib,subprocess
from pathlib import Path
SHA='c9b4bb1648595a27a566f0854694332bca58dd78'
PATCHES={
 'include/mega/osx/megafs.h':('#include <CoreServices/CoreServices.h>','#include <TargetConditionals.h>\n#if TARGET_OS_IOS\n#include <CoreFoundation/CoreFoundation.h>\n#include <dispatch/dispatch.h>\n#else\n#include <CoreServices/CoreServices.h>\n#endif'),
 'cmake/modules/sdklib_target.cmake':('''    if(APPLE)
        target_link_libraries(SDKlib PRIVATE
            "-framework CoreServices"
            "-framework Cocoa"
            "-framework SystemConfiguration"
            "-framework DiskArbitration"
            "-framework CoreFoundation"
        )
    endif()''','''    if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
        # Public iOS frameworks only; iOS filesystem code already excludes
        # desktop DiskArbitration, and optional sync/preview features are off.
        target_link_libraries(SDKlib PRIVATE
            "-framework Foundation"
            "-framework CoreFoundation"
            "-framework Security"
            "-framework SystemConfiguration"
            "-framework UIKit"
            "-framework CoreGraphics"
            "-framework CoreImage"
            "-framework ImageIO"
            "-framework AVFoundation"
            "-framework QuickLookThumbnailing"
            "-framework UniformTypeIdentifiers"
        )
    elseif(APPLE)
        target_link_libraries(SDKlib PRIVATE
            "-framework CoreServices"
            "-framework Cocoa"
            "-framework SystemConfiguration"
            "-framework DiskArbitration"
            "-framework CoreFoundation"
        )
    endif()''')}
def run(root,check):
    def require(ok,message):
        if not ok:raise ValueError(message)
    require(subprocess.check_output(['git','-C',str(root),'rev-parse','HEAD'],text=True).strip()==SHA,'Wrong SDK revision')
    require(not subprocess.check_output(['git','-C',str(root),'status','--porcelain'],text=True),'SDK checkout is not pristine')
    digest=lambda b:hashlib.sha256(b).hexdigest()
    for relative,(before,after) in PATCHES.items():
        path=root/relative;raw=path.read_bytes()
        require(raw==subprocess.check_output(['git','-C',str(root),'show',f'{SHA}:{relative}']),'Wrong SDK preimage: '+relative)
        newline=b'\r\n' if b'\r\n' in raw else b'\n'
        old=newline.join(before.encode().split(b'\n'));new=newline.join(after.encode().split(b'\n'))
        require(raw.count(old)==1,'Unexpected pinned patch context: '+relative)
        patched=raw.replace(old,new)
        print(relative,digest(raw),digest(patched))
        if not check:path.write_bytes(patched)
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('sdk',type=Path);p.add_argument('--check',action='store_true');a=p.parse_args()
    run(a.sdk,a.check)
