// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Every result contains exactly "value" (NSNull for void) or a fixed "error".
// Call operations on a private serial queue; cancel alone is thread safe.
@interface OCFSourceTransport : NSObject
- (nullable instancetype)initWithPrivateSessionDirectory:(NSURL *)directory NS_SWIFT_NAME(init(privateSessionDirectory:));
- (NSDictionary<NSString *,id> *)openLink:(NSString *)link key:(nullable NSString *)key password:(nullable NSString *)password NS_SWIFT_NAME(open(link:key:password:));
- (NSDictionary<NSString *,id> *)listParent:(nullable NSString *)parent NS_SWIFT_NAME(list(parent:));
- (NSDictionary<NSString *,id> *)refresh;
- (NSDictionary<NSString *,id> *)prepareDownload;
- (NSDictionary<NSString *,id> *)downloadItem:(NSString *)item revision:(NSString *)revision progress:(void (^)(int64_t received,int64_t total))progress NS_SWIFT_NAME(download(item:revision:progress:));
- (void)cancel;
- (NSDictionary<NSString *,id> *)disposeToken:(NSString *)token NS_SWIFT_NAME(dispose(token:));
- (void)close;
@end
NS_ASSUME_NONNULL_END
