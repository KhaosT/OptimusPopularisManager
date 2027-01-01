//
//  OPMDeviceManager.h
//  OptimusPopularisManager
//

#import <Foundation/Foundation.h>

FOUNDATION_EXPORT NSString * const OPMDeviceManagerErrorDomain;
FOUNDATION_EXPORT NSString * const OPMDeviceWriteDidCompleteNotification;
FOUNDATION_EXPORT NSString * const OPMDeviceWritePathKey;
FOUNDATION_EXPORT NSString * const OPMDeviceWriteErrorKey;

typedef NS_ENUM(NSInteger, OPMDeviceManagerErrorCode) {
    OPMDeviceManagerErrorNotMounted = 1
};

@interface OPMDeviceManager : NSObject

+ (NSURL *)deviceDirectoryURL;
+ (BOOL)isAvailable;
+ (BOOL)writeData:(NSData *)data toRelativePath:(NSString *)relativePath error:(NSError **)error;

@end
