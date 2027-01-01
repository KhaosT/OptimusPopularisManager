//
//  OPMMacroEditorWindowController.h
//  OptimusPopularisManager
//

#import <Cocoa/Cocoa.h>

@class OPMProfileStore;

@interface OPMMacroEditorWindowController : NSWindowController

- (instancetype)initWithKeyIndex:(NSInteger)keyIndex
                 bundleIdentifier:(NSString *)bundleIdentifier
                      profileStore:(OPMProfileStore *)profileStore;

@end
