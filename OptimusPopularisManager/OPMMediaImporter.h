//
//  OPMMediaImporter.h
//  OptimusPopularisManager
//

#import <AppKit/AppKit.h>

@interface OPMMediaImporter : NSObject

+ (NSImage *)imageForMediaAtURL:(NSURL *)url error:(NSError **)error;

@end
