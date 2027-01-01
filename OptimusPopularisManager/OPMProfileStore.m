//
//  OPMProfileStore.m
//  OptimusPopularisManager
//

#import "OPMProfileStore.h"

NSString * const OPMKeyboardImageDidChangeNotification = @"OPMKeyboardImageDidChangeNotification";
NSString * const OPMKeyboardMacroEditRequestedNotification = @"OPMKeyboardMacroEditRequestedNotification";
NSString * const OPMKeyboardKeySelectedNotification = @"OPMKeyboardKeySelectedNotification";
NSString * const OPMDefaultProfileIdentifier = @"__default__";

@interface OPMProfileStore ()

@property (nonatomic, strong) NSURL *profilesDirectoryURL;

@end

@implementation OPMProfileStore

+ (instancetype)sharedStore
{
    static OPMProfileStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        store = [[self alloc] init];
    });
    return store;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        NSError *error = nil;
        NSURL *applicationSupportURL = [[NSFileManager defaultManager] URLForDirectory:NSApplicationSupportDirectory
                                                                               inDomain:NSUserDomainMask
                                                                      appropriateForURL:nil
                                                                                 create:YES
                                                                                  error:&error];
        if (!applicationSupportURL) {
            NSLog(@"Could not locate Application Support: %@", error);
            return self;
        }
        NSURL *applicationDirectoryURL = [applicationSupportURL URLByAppendingPathComponent:@"OptimusPopularisManager" isDirectory:YES];
        _profilesDirectoryURL = [applicationDirectoryURL URLByAppendingPathComponent:@"Profiles" isDirectory:YES];
        if (![[NSFileManager defaultManager] createDirectoryAtURL:_profilesDirectoryURL
                                     withIntermediateDirectories:YES
                                                      attributes:nil
                                                           error:&error]) {
            NSLog(@"Could not create profile directory: %@", error);
            _profilesDirectoryURL = nil;
        }
    }
    return self;
}

- (NSURL *)profileDirectoryURLForBundleIdentifier:(NSString *)bundleIdentifier
{
    if (bundleIdentifier.length == 0 || [bundleIdentifier containsString:@"/"] ||
        [bundleIdentifier isEqualToString:@"."] || [bundleIdentifier isEqualToString:@".."] || !_profilesDirectoryURL) {
        return nil;
    }
    return [_profilesDirectoryURL URLByAppendingPathComponent:bundleIdentifier isDirectory:YES];
}

- (BOOL)writePropertyList:(id)propertyList toURL:(NSURL *)url error:(NSError **)error
{
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:propertyList
                                                               format:NSPropertyListBinaryFormat_v1_0
                                                              options:0
                                                                error:error];
    return data && [data writeToURL:url options:NSDataWritingAtomic error:error];
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)profiles
{
    if (!_profilesDirectoryURL) {
        return @[];
    }

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSError *directoryError = nil;
    NSArray<NSURL *> *profileURLs = [fileManager contentsOfDirectoryAtURL:_profilesDirectoryURL
                                                includingPropertiesForKeys:nil
                                                                   options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                     error:&directoryError];
    if (!profileURLs) {
        NSLog(@"Could not read application profiles: %@", directoryError);
        return @[];
    }
    NSMutableArray *profiles = [NSMutableArray array];
    for (NSURL *profileURL in profileURLs) {
        NSDictionary *metadata = [NSDictionary dictionaryWithContentsOfURL:[profileURL URLByAppendingPathComponent:@"Profile.plist"]];
        NSString *bundleIdentifier = metadata[@"bundleIdentifier"];
        NSString *displayName = metadata[@"displayName"];
        if (bundleIdentifier.length && displayName.length) {
            [profiles addObject:@{@"bundleIdentifier": bundleIdentifier, @"displayName": displayName}];
        }
    }
    return [profiles sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *first, NSDictionary *second) {
        return [first[@"displayName"] localizedCaseInsensitiveCompare:second[@"displayName"]];
    }];
}

- (BOOL)registerApplicationAtURL:(NSURL *)applicationURL error:(NSError **)error
{
    NSBundle *applicationBundle = [NSBundle bundleWithURL:applicationURL];
    NSString *bundleIdentifier = applicationBundle.bundleIdentifier;
    NSURL *profileURL = [self profileDirectoryURLForBundleIdentifier:bundleIdentifier];
    if (!profileURL) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteInvalidFileNameError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The selected application has no valid bundle identifier."}];
        }
        return NO;
    }

    NSError *directoryError = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtURL:profileURL
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:&directoryError]) {
        if (error) {
            *error = directoryError;
        }
        return NO;
    }

    NSString *displayName = applicationBundle.infoDictionary[@"CFBundleDisplayName"] ?: applicationBundle.infoDictionary[@"CFBundleName"] ?: applicationURL.lastPathComponent.stringByDeletingPathExtension;
    NSDictionary *metadata = @{@"bundleIdentifier": bundleIdentifier, @"displayName": displayName};
    return [self writePropertyList:metadata toURL:[profileURL URLByAppendingPathComponent:@"Profile.plist"] error:error];
}

- (NSImage *)imageForKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier
{
    NSURL *profileURL = [self profileDirectoryURLForBundleIdentifier:bundleIdentifier];
    if (!profileURL) {
        return nil;
    }
    NSURL *imageURL = [[profileURL URLByAppendingPathComponent:@"Images" isDirectory:YES]
                       URLByAppendingPathComponent:[NSString stringWithFormat:@"%03ld.png", (long)key]];
    return [[NSImage alloc] initWithContentsOfURL:imageURL];
}

- (BOOL)saveImage:(NSImage *)image forKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier error:(NSError **)error
{
    NSURL *profileURL = [self profileDirectoryURLForBundleIdentifier:bundleIdentifier];
    if (!profileURL || !image) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteInvalidFileNameError
                                     userInfo:@{NSLocalizedDescriptionKey: @"A profile and image are required."}];
        }
        return NO;
    }

    NSURL *imagesURL = [profileURL URLByAppendingPathComponent:@"Images" isDirectory:YES];
    if (![[NSFileManager defaultManager] createDirectoryAtURL:imagesURL
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:error]) {
        return NO;
    }

    NSBitmapImageRep *representation = [[NSBitmapImageRep alloc] initWithData:image.TIFFRepresentation];
    if (!representation) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteUnknownError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The image could not be converted to a bitmap."}];
        }
        return NO;
    }
    NSData *imageData = [representation representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    if (!imageData) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteUnknownError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The image could not be encoded as PNG."}];
        }
        return NO;
    }
    NSURL *imageURL = [imagesURL URLByAppendingPathComponent:[NSString stringWithFormat:@"%03ld.png", (long)key]];
    return [imageData writeToURL:imageURL options:NSDataWritingAtomic error:error];
}

- (NSURL *)macroURLForKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier
{
    NSURL *profileURL = [self profileDirectoryURLForBundleIdentifier:bundleIdentifier];
    if (!profileURL) {
        return nil;
    }
    return [profileURL URLByAppendingPathComponent:[NSString stringWithFormat:@"Macro-%03ld.plist", (long)key]];
}

- (NSArray<NSString *> *)macroStepsForKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier error:(NSError **)error
{
    NSURL *macroURL = [self macroURLForKey:key bundleIdentifier:bundleIdentifier];
    if (!macroURL) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileReadInvalidFileNameError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The macro profile is invalid."}];
        }
        return @[];
    }
    if (![[NSFileManager defaultManager] fileExistsAtPath:macroURL.path]) {
        return @[];
    }
    NSError *readError = nil;
    NSData *data = [NSData dataWithContentsOfURL:macroURL options:0 error:&readError];
    id propertyList = data ? [NSPropertyListSerialization propertyListWithData:data
                                                                         options:NSPropertyListImmutable
                                                                          format:nil
                                                                           error:&readError] : nil;
    if (![propertyList isKindOfClass:[NSArray class]]) {
        if (error) {
            *error = readError ?: [NSError errorWithDomain:NSCocoaErrorDomain
                                                       code:NSFileReadCorruptFileError
                                                   userInfo:@{NSLocalizedDescriptionKey: @"The saved macro is not a list of steps."}];
        }
        return @[];
    }
    NSPredicate *stringStep = [NSPredicate predicateWithBlock:^BOOL(id value, NSDictionary *bindings) {
        return [value isKindOfClass:[NSString class]];
    }];
    NSArray *steps = [propertyList filteredArrayUsingPredicate:stringStep];
    if (steps.count != [propertyList count] && error) {
        *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                     code:NSFileReadCorruptFileError
                                 userInfo:@{NSLocalizedDescriptionKey: @"The saved macro contains a non-text step."}];
    }
    return steps;
}

- (BOOL)saveMacroSteps:(NSArray<NSString *> *)steps forKey:(NSInteger)key bundleIdentifier:(NSString *)bundleIdentifier error:(NSError **)error
{
    if (steps.count > 32 || ![self profileDirectoryURLForBundleIdentifier:bundleIdentifier] ||
        [steps indexOfObjectPassingTest:^BOOL(id value, NSUInteger index, BOOL *stop) {
            return ![value isKindOfClass:[NSString class]];
        }] != NSNotFound) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteInvalidFileNameError
                                     userInfo:@{NSLocalizedDescriptionKey: @"A macro must have a valid profile, text-only steps, and no more than 32 steps."}];
        }
        return NO;
    }

    NSURL *profileURL = [self profileDirectoryURLForBundleIdentifier:bundleIdentifier];
    if (![[NSFileManager defaultManager] createDirectoryAtURL:profileURL
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:error]) {
        return NO;
    }
    return [self writePropertyList:steps toURL:[self macroURLForKey:key bundleIdentifier:bundleIdentifier] error:error];
}

@end
