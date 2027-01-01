// SPDX-License-Identifier: Apache-2.0
#import "include/SourceTransport.h"
#import <AudioToolbox/AudioToolbox.h>
#include "../../native/audio_sources/mega_folder_session.h"
#include <memory>
#include <cstring>
namespace {
using namespace ocf::audio_sources;
std::string text(NSString *value) {
    const char *raw = [value UTF8String];
    if (raw == nullptr || [value lengthOfBytesUsingEncoding:NSUTF8StringEncoding] != strlen(raw)) throw Failure("INVALID_INPUT");
    return std::string(raw);
}
std::optional<std::string> optionalText(NSString *value) {
    return value ? std::optional<std::string>(text(value)) : std::nullopt;
}
NSString *string(const std::string &value) {
    NSString *result = [[NSString alloc] initWithBytes:value.data() length:value.size() encoding:NSUTF8StringEncoding];
    if (!result) throw Failure("UNAVAILABLE");
    return result;
}
NSDictionary *ok(id value = [NSNull null]) { return @{@"value":value}; }
NSDictionary *fail(const char *code) {
    // Fixed vocabulary only: no SDK errors, credential, path or exception text.
    NSSet *allowed = [NSSet setWithArray:@[@"INVALID_INPUT",@"ACCESS",@"REVOKED",@"QUOTA",@"OFFLINE",@"LOW_SPACE",@"CANCELLED",@"BUSY",@"CLOSED",@"CHANGED",@"TRANSFER",@"UNAVAILABLE"]];
    NSString *fixed = code ? [NSString stringWithUTF8String:code] : nil;
    return @{@"error": (fixed && [allowed containsObject:fixed]) ? fixed : @"UNAVAILABLE"};
}
NSNumber *audioChannels(NSURL *url) {
    AudioFileID file = nullptr;
    if (AudioFileOpenURL((__bridge CFURLRef)url,kAudioFileReadPermission,0,&file) != noErr || !file) return nil;
    AudioStreamBasicDescription format{};
    UInt32 size = sizeof(format);
    OSStatus rc = AudioFileGetProperty(file,kAudioFilePropertyDataFormat,&size,&format);
    AudioFileClose(file);
    return rc==noErr && format.mChannelsPerFrame>0 && format.mChannelsPerFrame<=32 ? @(format.mChannelsPerFrame) : nil;
}
}
@implementation OCFSourceTransport {
    std::unique_ptr<ocf::audio_sources::MegaFolderSession> _session;
}
- (instancetype)initWithPrivateSessionDirectory:(NSURL *)directory {
    self=[super init];
    if (!self || !directory.isFileURL) return nil;
    try {
        _session=std::make_unique<ocf::audio_sources::MegaFolderSession>(std::filesystem::path(directory.fileSystemRepresentation));
    } catch (...) { return nil; }
    return self;
}
- (NSDictionary *)openLink:(NSString *)link key:(NSString *)key password:(NSString *)password {
    try { _session->open(text(link),optionalText(key),optionalText(password));return ok(); }
    catch(const ocf::audio_sources::Failure& error){return fail(error.what());}catch(...){return fail(nullptr);}
}
- (NSDictionary *)listParent:(NSString *)parent {
    try {
        NSMutableArray *rows=[NSMutableArray array];
        for (const auto &item:_session->list(optionalText(parent))) {
            [rows addObject:@{@"id":string(item.id),@"revision":string(item.revision),@"name":string(item.name),@"folder":@(item.folder),@"bytes":@(item.bytes)}];
        }
        return ok(rows);
    }catch(const ocf::audio_sources::Failure& error){return fail(error.what());}catch(...){return fail(nullptr);}
}
- (NSDictionary *)refresh {
    try{_session->refresh();return ok();}catch(const ocf::audio_sources::Failure& error){return fail(error.what());}catch(...){return fail(nullptr);}
}
- (NSDictionary *)prepareDownload {
    try{_session->prepare_download();return ok();}catch(const ocf::audio_sources::Failure& error){return fail(error.what());}catch(...){return fail(nullptr);}
}
- (NSDictionary *)downloadItem:(NSString *)item revision:(NSString *)revision progress:(void (^)(int64_t,int64_t))progress {
    try {
        auto file=_session->download(text(item),text(revision),[progress](int64_t got,int64_t total){@autoreleasepool {progress(got,total);}});
        auto utf8=file.path.u8string();
        NSString *path=string(std::string(reinterpret_cast<const char*>(utf8.data()),utf8.size()));
        NSURL *url=[NSURL fileURLWithPath:path];
        NSNumber *channels=audioChannels(url);
        return ok(@{@"token":string(file.token),@"path":path,@"bytes":@(file.bytes),@"channels":channels ? channels : (id)[NSNull null]});
    } catch(const ocf::audio_sources::Failure& error){return fail(error.what());}catch(...){return fail(nullptr);}
}
- (void)cancel {if(_session)_session->cancel();}
- (NSDictionary *)disposeToken:(NSString *)token {
    try{_session->dispose(text(token));return ok();}catch(const ocf::audio_sources::Failure& error){return fail(error.what());}catch(...){return fail(nullptr);}
}
- (void)close {if(_session)_session->close();}
@end
