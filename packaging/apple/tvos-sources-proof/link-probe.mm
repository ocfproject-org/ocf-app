// SPDX-License-Identifier: Apache-2.0
// Credential-free link proof: no open, list, provider traffic or media.
#import <Foundation/Foundation.h>
#import "SourceTransport.h"
int main() {
    @autoreleasepool {
        // Allocating a fresh local provider handle is only a compile/link
        // reachability proof. Do not execute this on an Apple device here.
        NSURL *path = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]] isDirectory:YES];
        OCFSourceTransport *transport = [[OCFSourceTransport alloc] initWithPrivateSessionDirectory:path];
        [transport close];
        return transport ? 0 : 1;
    }
}
