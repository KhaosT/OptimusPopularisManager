//
//  OPMKeyboardView.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/5/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMKeyboardView.h"
#import "OPMKeyboard.h"
#import "OPMKeyButtonView.h"
#import "OPMKeyButton.h"
#import "OPMProfileStore.h"
#import "OPMMediaImporter.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface OPMKeyboardView (){
    NSMutableDictionary *_keyImageDict;
    OPMKeyboard         *_keyboard;
}

@end

@implementation OPMKeyboardView

- (OPMKeyboardView *)initWithKeyboard:(OPMKeyboard *)keyboard Dictionary:(NSDictionary *)dict
{
    if (self = [super initWithFrame:CGRectMake(-2, 0, 804, 512)]) {
        _keyboard = keyboard;
        _keyImageDict = [[NSMutableDictionary alloc]init];
        NSImageView *background = [[NSImageView alloc]initWithFrame:self.frame];
        [background setImage:[NSImage imageNamed:@"keyboard.png"]];
        [self addSubview:background];
        [[dict objectForKey:@"defaultLayout"] enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            NSInteger keyIndex = [key integerValue];
            NSPoint position = NSPointFromString([obj objectForKey:@"viewLocation"]);
            NSSize  keySize = NSSizeFromString([[[dict objectForKey:@"screenSizes"] objectForKey:key] objectForKey:@"screenSize"]);
            OPMKeyButtonView *button = [[OPMKeyButtonView alloc]initWithFrame:CGRectMake(position.x, position.y, keySize.width/2, keySize.height/2)];
            button.tag = keyIndex;
            
            [button setWantsLayer: YES];  // edit: enable the layer for the view.  Thanks omz
            button.layer.borderWidth = 1.0;
            button.layer.cornerRadius = 8.0;
            button.layer.masksToBounds = YES;
            
            [button setImageScaling:NSImageScaleAxesIndependently];
            [button setTarget:self];
            [button setAction:@selector(updateButton:)];
            button.editable = NO;
            NSMenu *keyMenu = [[NSMenu alloc] initWithTitle:@""];
            NSMenuItem *importMediaItem = [[NSMenuItem alloc] initWithTitle:@"Загрузить изображение, GIF или видео (первый кадр)…"
                                                                     action:@selector(importMediaForKey:)
                                                              keyEquivalent:@""];
            importMediaItem.target = self;
            importMediaItem.representedObject = @(keyIndex);
            [keyMenu addItem:importMediaItem];
            [keyMenu addItem:[NSMenuItem separatorItem]];
            NSMenuItem *editMacroItem = [[NSMenuItem alloc] initWithTitle:@"Настроить макрос…"
                                                                   action:@selector(editMacroForKey:)
                                                            keyEquivalent:@""];
            editMacroItem.target = self;
            editMacroItem.representedObject = @(keyIndex);
            [keyMenu addItem:editMacroItem];
            button.menu = keyMenu;
            OPMKeyButton *keyButton = [[[dict objectForKey:@"screenSizes"] objectForKey:key] objectForKey:@"button"];
            button.image = [keyButton currentImage];
            [self addSubview:button];
            [_keyImageDict setObject:keyButton forKey:key];
        }];
    }
    return self;
}

- (void)updateButton:(NSImageView *)sender {
    [_keyboard updateButton:[NSString stringWithFormat:@"%li",(long)sender.tag] withImage:sender.image];
    [[NSNotificationCenter defaultCenter] postNotificationName:OPMKeyboardImageDidChangeNotification
                                                        object:self
                                                      userInfo:@{@"key": @(sender.tag), @"image": sender.image}];
}

- (void)refreshImages
{
    for (NSView *subview in self.subviews) {
        if ([subview isKindOfClass:[NSImageView class]] && subview.tag > 0) {
            OPMKeyButton *keyButton = _keyImageDict[[NSString stringWithFormat:@"%ld", (long)subview.tag]];
            ((NSImageView *)subview).image = [keyButton currentImage];
        }
    }
}

- (void)selectKeyIndex:(NSInteger)keyIndex
{
    for (NSView *subview in self.subviews) {
        if (![subview isKindOfClass:[OPMKeyButtonView class]]) {
            continue;
        }
        OPMKeyButtonView *button = (OPMKeyButtonView *)subview;
        BOOL selected = button.tag == keyIndex;
        button.layer.borderWidth = selected ? 2.0 : 1.0;
        button.layer.borderColor = selected ? [NSColor systemBlueColor].CGColor : [NSColor colorWithWhite:0.35 alpha:1.0].CGColor;
    }
}

- (void)editMacroForKey:(NSMenuItem *)sender
{
    [[NSNotificationCenter defaultCenter] postNotificationName:OPMKeyboardMacroEditRequestedNotification
                                                        object:self
                                                      userInfo:@{@"key": sender.representedObject}];
}

- (void)importMediaForKey:(NSMenuItem *)sender
{
    [self importMediaForKeyIndex:[sender.representedObject integerValue]];
}

- (void)importMediaForKeyIndex:(NSInteger)keyIndex
{
    [self selectKeyIndex:keyIndex];
    [[NSNotificationCenter defaultCenter] postNotificationName:OPMKeyboardKeySelectedNotification
                                                        object:self
                                                      userInfo:@{@"key": @(keyIndex)}];

    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    if (@available(macOS 12.0, *)) {
        panel.allowedContentTypes = @[UTTypeImage, UTTypeMovie];
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        panel.allowedFileTypes = @[@"png", @"jpg", @"jpeg", @"gif", @"tif", @"tiff", @"bmp", @"heic", @"mov", @"mp4", @"m4v"];
#pragma clang diagnostic pop
    }
    panel.prompt = @"Выбрать файл";
    if ([panel runModal] != NSModalResponseOK || !panel.URL) {
        return;
    }

    NSError *error = nil;
    NSImage *image = [OPMMediaImporter imageForMediaAtURL:panel.URL error:&error];
    if (!image) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Не удалось загрузить файл";
        alert.informativeText = error.localizedDescription ?: @"Не удалось обработать выбранный файл.";
        [alert runModal];
        return;
    }

    for (NSView *subview in self.subviews) {
        if ([subview isKindOfClass:[NSImageView class]] && subview.tag == keyIndex) {
            ((NSImageView *)subview).image = image;
            [self updateButton:(NSImageView *)subview];
            return;
        }
    }
}

- (id)initWithFrame:(NSRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        // Initialization code here.
    }
    return self;
}

- (void)drawRect:(NSRect)dirtyRect
{
    [super drawRect:dirtyRect];
    
    // Drawing code here.
}

@end
