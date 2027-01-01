//
//  OPMAppDelegate.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/4/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMAppDelegate.h"
#import "OPMKeyboard.h"
#import "OPMKeyboardView.h"
#import "OPMProfileStore.h"
#import "OPMMacroEditorWindowController.h"
#import "OPMDeviceManager.h"
#import "OPMUpdateQueue.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface OPMAppDelegate (){
    OPMKeyboard *_keyboard;
    OPMKeyboardView *_keyboardView;
    OPMProfileStore *_profileStore;
    NSPopUpButton *_profilePopup;
    NSButton *_automaticProfileSwitchingButton;
    NSTextField *_deviceStatusField;
    NSTextField *_brightnessField;
    NSSlider *_brightnessSlider;
    NSString *_selectedProfileBundleIdentifier;
    NSString *_lastActiveApplicationBundleIdentifier;
    NSMutableArray<OPMMacroEditorWindowController *> *_macroEditorControllers;
}

@end

@implementation OPMAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification
{
    _keyboard = [[OPMKeyboard alloc]initWithType:@"Popularis"];
    _keyboardView = [_keyboard keyboardView];
    [_window.contentView addSubview:_keyboardView];
    _profileStore = [OPMProfileStore sharedStore];
    _macroEditorControllers = [NSMutableArray array];
    _selectedProfileBundleIdentifier = OPMDefaultProfileIdentifier;
    [self installProfileControls];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardImageDidChange:)
                                                 name:OPMKeyboardImageDidChangeNotification
                                               object:_keyboardView];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(macroEditRequested:)
                                                 name:OPMKeyboardMacroEditRequestedNotification
                                               object:_keyboardView];
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver:self
                                                           selector:@selector(applicationDidActivate:)
                                                               name:NSWorkspaceDidActivateApplicationNotification
                                                             object:nil];
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver:self
                                                           selector:@selector(deviceMountChanged:)
                                                               name:NSWorkspaceDidMountNotification
                                                             object:nil];
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver:self
                                                           selector:@selector(deviceMountChanged:)
                                                               name:NSWorkspaceDidUnmountNotification
                                                             object:nil];
}

- (void)installProfileControls
{
    NSRect windowFrame = _window.frame;
    windowFrame.size.height += 86;
    [_window setFrame:windowFrame display:YES];

    _profilePopup = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(14, 562, 240, 26) pullsDown:NO];
    _profilePopup.target = self;
    _profilePopup.action = @selector(profileSelectionChanged:);
    [_window.contentView addSubview:_profilePopup];

    _automaticProfileSwitchingButton = [[NSButton alloc] initWithFrame:NSMakeRect(270, 561, 190, 28)];
    _automaticProfileSwitchingButton.buttonType = NSButtonTypeSwitch;
    _automaticProfileSwitchingButton.title = @"Switch with active app";
    _automaticProfileSwitchingButton.state = NSControlStateValueOn;
    _automaticProfileSwitchingButton.target = self;
    _automaticProfileSwitchingButton.action = @selector(automaticProfileSwitchingChanged:);
    [_window.contentView addSubview:_automaticProfileSwitchingButton];

    _deviceStatusField = [[NSTextField alloc] initWithFrame:NSMakeRect(460, 563, 170, 22)];
    _deviceStatusField.editable = NO;
    _deviceStatusField.bezeled = NO;
    _deviceStatusField.drawsBackground = NO;
    _deviceStatusField.font = [NSFont systemFontOfSize:12];
    [_window.contentView addSubview:_deviceStatusField];
    [self updateDeviceStatus];

    NSButton *addApplicationButton = [[NSButton alloc] initWithFrame:NSMakeRect(640, 561, 140, 28)];
    addApplicationButton.title = @"Add app profile…";
    addApplicationButton.bezelStyle = NSBezelStyleRounded;
    addApplicationButton.target = self;
    addApplicationButton.action = @selector(addApplicationProfile:);
    [_window.contentView addSubview:addApplicationButton];

    NSTextField *brightnessLabel = [[NSTextField alloc] initWithFrame:NSMakeRect(14, 527, 95, 20)];
    brightnessLabel.stringValue = @"Brightness";
    brightnessLabel.editable = NO;
    brightnessLabel.bezeled = NO;
    brightnessLabel.drawsBackground = NO;
    [_window.contentView addSubview:brightnessLabel];

    _brightnessSlider = [[NSSlider alloc] initWithFrame:NSMakeRect(104, 525, 240, 24)];
    _brightnessSlider.minValue = 0;
    _brightnessSlider.maxValue = 100;
    _brightnessSlider.integerValue = 50;
    _brightnessSlider.continuous = NO;
    _brightnessSlider.target = self;
    _brightnessSlider.action = @selector(updateBrightness:);
    [_window.contentView addSubview:_brightnessSlider];

    _brightnessField = [[NSTextField alloc] initWithFrame:NSMakeRect(350, 527, 40, 20)];
    _brightnessField.stringValue = @"50";
    _brightnessField.editable = NO;
    _brightnessField.bezeled = NO;
    _brightnessField.drawsBackground = NO;
    [_window.contentView addSubview:_brightnessField];

    [self rebuildProfilePopup];
}

- (void)rebuildProfilePopup
{
    NSString *selectedIdentifier = _selectedProfileBundleIdentifier;
    [_profilePopup removeAllItems];
    [_profilePopup addItemWithTitle:@"Default profile"];
    _profilePopup.lastItem.representedObject = OPMDefaultProfileIdentifier;
    for (NSDictionary<NSString *, NSString *> *profile in [_profileStore profiles]) {
        [_profilePopup addItemWithTitle:profile[@"displayName"]];
        _profilePopup.lastItem.representedObject = profile[@"bundleIdentifier"];
    }

    for (NSMenuItem *item in _profilePopup.itemArray) {
        if ([item.representedObject isEqualToString:selectedIdentifier]) {
            [_profilePopup selectItem:item];
            break;
        }
    }
}

- (void)applyProfileWithBundleIdentifier:(NSString *)bundleIdentifier
{
    _selectedProfileBundleIdentifier = bundleIdentifier ?: OPMDefaultProfileIdentifier;
    [_keyboard resetButtonImages];
    for (NSInteger key = 1; key <= 78; key++) {
        NSImage *image = [_profileStore imageForKey:key bundleIdentifier:_selectedProfileBundleIdentifier];
        if (image) {
            [_keyboard updateButton:[NSString stringWithFormat:@"%ld", (long)key] withImage:image];
        }
    }
    [_keyboardView refreshImages];
    [self rebuildProfilePopup];
}

- (IBAction)profileSelectionChanged:(NSPopUpButton *)sender
{
    _automaticProfileSwitchingButton.state = NSControlStateValueOff;
    [self applyProfileWithBundleIdentifier:sender.selectedItem.representedObject];
}

- (IBAction)automaticProfileSwitchingChanged:(NSButton *)sender
{
    if (sender.state == NSControlStateValueOn) {
        NSString *bundleIdentifier = _lastActiveApplicationBundleIdentifier ?: [NSWorkspace sharedWorkspace].frontmostApplication.bundleIdentifier;
        [self applyProfileWithBundleIdentifier:bundleIdentifier];
    }
}

- (IBAction)addApplicationProfile:(id)sender
{
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.treatsFilePackagesAsDirectories = NO;
    if (@available(macOS 12.0, *)) {
        panel.allowedContentTypes = @[UTTypeApplication];
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        panel.allowedFileTypes = @[@"app"];
#pragma clang diagnostic pop
    }
    panel.prompt = @"Add Profile";
    if ([panel runModal] != NSModalResponseOK || !panel.URL) {
        return;
    }

    NSError *error = nil;
    if (![_profileStore registerApplicationAtURL:panel.URL error:&error]) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Could not add application profile";
        alert.informativeText = error.localizedDescription ?: @"The selected application could not be registered.";
        [alert runModal];
        return;
    }

    NSString *bundleIdentifier = [NSBundle bundleWithURL:panel.URL].bundleIdentifier;
    [self rebuildProfilePopup];
    [self applyProfileWithBundleIdentifier:bundleIdentifier];
    _automaticProfileSwitchingButton.state = NSControlStateValueOn;
}

- (void)applicationDidActivate:(NSNotification *)notification
{
    NSRunningApplication *application = notification.userInfo[NSWorkspaceApplicationKey];
    if (![application.bundleIdentifier isEqualToString:[[NSBundle mainBundle] bundleIdentifier]]) {
        _lastActiveApplicationBundleIdentifier = application.bundleIdentifier;
    } else {
        return;
    }
    if (_automaticProfileSwitchingButton.state == NSControlStateValueOn) {
        [self applyProfileWithBundleIdentifier:application.bundleIdentifier];
    }
}

- (void)deviceMountChanged:(NSNotification *)notification
{
    [self updateDeviceStatus];
    if ([OPMKeyboard isAvailable]) {
        [_keyboard updateLayoutFile];
        [_keyboard syncCurrentImages];
    }
}

- (void)updateDeviceStatus
{
    BOOL connected = [OPMKeyboard isAvailable];
    _deviceStatusField.stringValue = connected ? @"Optimus Popularis connected" : @"Optimus Popularis not connected";
    _deviceStatusField.textColor = connected ? [NSColor systemGreenColor] : [NSColor secondaryLabelColor];
}

- (IBAction)updateBrightness:(NSSlider *)sender
{
    NSInteger brightness = sender.integerValue;
    _brightnessField.integerValue = brightness;
    NSData *commandData = [[NSString stringWithFormat:@"b%03ld", (long)brightness] dataUsingEncoding:NSUTF8StringEncoding];
    [[OPMUpdateQueue sharedQueue] addOperationWithBlock:^{
        NSError *error = nil;
        if (![OPMDeviceManager writeData:commandData toRelativePath:@"order.sys" error:&error] &&
            ![error.domain isEqualToString:OPMDeviceManagerErrorDomain]) {
            NSLog(@"Could not update device brightness: %@", error);
        }
    }];
}

- (void)keyboardImageDidChange:(NSNotification *)notification
{
    NSInteger key = [notification.userInfo[@"key"] integerValue];
    NSImage *image = notification.userInfo[@"image"];
    NSError *error = nil;
    if (![_profileStore saveImage:image
                           forKey:key
                 bundleIdentifier:_selectedProfileBundleIdentifier
                            error:&error]) {
        NSLog(@"Could not save profile image for key %ld: %@", (long)key, error);
    }
}

- (void)macroEditRequested:(NSNotification *)notification
{
    NSInteger keyIndex = [notification.userInfo[@"key"] integerValue];
    OPMMacroEditorWindowController *editor = [[OPMMacroEditorWindowController alloc]
                                               initWithKeyIndex:keyIndex
                                               bundleIdentifier:_selectedProfileBundleIdentifier
                                               profileStore:_profileStore];
    [_macroEditorControllers addObject:editor];
    [editor showWindow:nil];
}

@end
