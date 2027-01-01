//
//  OPMProfileStore.h
//  OptimusPopularisManager
//

#import <AppKit/AppKit.h>

FOUNDATION_EXPORT NSString * const OPMKeyboardImageDidChangeNotification;
FOUNDATION_EXPORT NSString * const OPMKeyboardMacroEditRequestedNotification;
FOUNDATION_EXPORT NSString * const OPMKeyboardKeySelectedNotification;
FOUNDATION_EXPORT NSString * const OPMDefaultProfileIdentifier;

@interface OPMProfileStore : NSObject

+ (instancetype)sharedStore;
- (NSArray<NSDictionary<NSString *, NSString *> *> *)profiles;
- (BOOL)registerApplicationAtURL:(NSURL *)applicationURL error:(NSError **)error;
- (NSImage *)imageForKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier;
- (BOOL)saveImage:(NSImage *)image forKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier error:(NSError **)error;
- (NSArray<NSString *> *)macroStepsForKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier error:(NSError **)error;
- (BOOL)saveMacroSteps:(NSArray<NSString *> *)steps forKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier error:(NSError **)error;

@end
