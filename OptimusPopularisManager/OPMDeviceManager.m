//
//  OPMDeviceManager.m
//  OptimusPopularisManager
//

#import "OPMDeviceManager.h"

NSString * const OPMDeviceManagerErrorDomain = @"org.oltica.OptimusPopularisManager.Device";
NSString * const OPMDeviceWriteDidCompleteNotification = @"OPMDeviceWriteDidCompleteNotification";
NSString * const OPMDeviceWritePathKey = @"path";
NSString * const OPMDeviceWriteErrorKey = @"error";

@implementation OPMDeviceManager

+ (NSURL *)deviceDirectoryURL
{
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSArray<NSURL *> *volumes = [fileManager mountedVolumeURLsIncludingResourceValuesForKeys:nil options:0];
    for (NSURL *volumeURL in volumes) {
        NSURL *deviceURL = [volumeURL URLByAppendingPathComponent:@"VOPTIMUS" isDirectory:YES];
        BOOL isDirectory = NO;
        if ([fileManager fileExistsAtPath:deviceURL.path isDirectory:&isDirectory] && isDirectory) {
            return deviceURL;
        }
    }
    return nil;
}

+ (BOOL)isAvailable
{
    return [self deviceDirectoryURL] != nil;
}

+ (BOOL)writeData:(NSData *)data toRelativePath:(NSString *)relativePath error:(NSError **)error
{
    if (!data || relativePath.length == 0 || relativePath.isAbsolutePath) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteInvalidFileNameError
                                     userInfo:@{NSLocalizedDescriptionKey: @"A relative device path and data are required."}];
        }
        return NO;
    }

    NSURL *deviceURL = [self deviceDirectoryURL];
    if (!deviceURL) {
        if (error) {
            *error = [NSError errorWithDomain:OPMDeviceManagerErrorDomain
                                         code:OPMDeviceManagerErrorNotMounted
                                     userInfo:@{NSLocalizedDescriptionKey: @"Optimus Popularis storage is not mounted."}];
        }
        return NO;
    }

    NSArray<NSString *> *components = [relativePath pathComponents];
    if ([components containsObject:@".."]) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteInvalidFileNameError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The device path cannot escape its VOPTIMUS directory."}];
        }
        return NO;
    }

    NSURL *destinationURL = deviceURL;
    for (NSString *component in components) {
        destinationURL = [destinationURL URLByAppendingPathComponent:component];
    }

    NSError *writeError = nil;
    BOOL written = [data writeToURL:destinationURL options:NSDataWritingAtomic error:&writeError];
    if (error) {
        *error = writeError;
    }
    if (written || ![writeError.domain isEqualToString:OPMDeviceManagerErrorDomain]) {
        NSMutableDictionary *userInfo = [@{OPMDeviceWritePathKey: relativePath} mutableCopy];
        if (writeError) {
            userInfo[OPMDeviceWriteErrorKey] = writeError;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:OPMDeviceWriteDidCompleteNotification
                                                                object:self
                                                              userInfo:userInfo];
        });
    }
    return written;
}

@end
