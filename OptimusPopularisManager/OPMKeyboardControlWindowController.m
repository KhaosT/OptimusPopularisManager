//
//  OPMKeyboardControlWindowController.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/6/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMKeyboardControlWindowController.h"
#import "OPMUpdateQueue.h"
#import "OPMDeviceManager.h"

@interface OPMKeyboardControlWindowController ()
@property (weak) IBOutlet NSTextField *commandField;
@property (weak) IBOutlet NSTextField *brightnessField;
- (IBAction)sendCommand:(id)sender;
- (IBAction)updateBrightness:(NSSlider *)sender;

@end

@implementation OPMKeyboardControlWindowController

- (id)initWithWindow:(NSWindow *)window
{
    self = [super initWithWindow:window];
    if (self) {
        // Initialization code here.
    }
    return self;
}

- (void)windowDidLoad
{
    [super windowDidLoad];
    
    // Implement this method to handle any initialization after your window controller's window has been loaded from its nib file.
}

- (IBAction)sendCommand:(id)sender {
    NSData *commandData = [[_commandField stringValue] dataUsingEncoding:NSUTF8StringEncoding];
    [[OPMUpdateQueue sharedQueue]addOperationWithBlock:^{
        NSError *error = nil;
        if (![OPMDeviceManager writeData:commandData toRelativePath:@"order.sys" error:&error] &&
            ![error.domain isEqualToString:OPMDeviceManagerErrorDomain]) {
            NSLog(@"Could not send device command: %@", error);
        }
    }];
}

- (IBAction)updateBrightness:(NSSlider *)sender {
    NSEvent *event = [[NSApplication sharedApplication] currentEvent];
    BOOL startingDrag = event.type == NSLeftMouseDown;
    BOOL endingDrag = event.type == NSLeftMouseUp;
    BOOL dragging = event.type == NSLeftMouseDragged;
    
    NSAssert(startingDrag || endingDrag || dragging, @"unexpected event type caused slider change: %@", event);
    
    if (startingDrag) {
        
    }
    
    _brightnessField.integerValue = sender.integerValue;
    
    if (endingDrag) {
        NSString *command = [NSString stringWithFormat:@"b%03li", sender.integerValue];
        NSData *commandData = [command dataUsingEncoding:NSUTF8StringEncoding];
        [[OPMUpdateQueue sharedQueue]addOperationWithBlock:^{
            NSError *error = nil;
            if (![OPMDeviceManager writeData:commandData toRelativePath:@"order.sys" error:&error] &&
                ![error.domain isEqualToString:OPMDeviceManagerErrorDomain]) {
                NSLog(@"Could not update device brightness: %@", error);
            }
        }];
    }
}

@end
