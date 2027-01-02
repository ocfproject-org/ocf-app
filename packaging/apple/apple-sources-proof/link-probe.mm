// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
#import "SourceTransport.h"
int main() {
  @autoreleasepool {
    // Link the actual transport and SDK, not a placeholder. No account,
    // provider request, external file or remote connection.
    Class transport=[OCFSourceTransport class];
    return transport ? 0 : 1;
  }
}
