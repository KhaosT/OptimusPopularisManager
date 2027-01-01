//
//  OPMKeyButtonView.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/5/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMKeyButtonView.h"
#import "OPMProfileStore.h"

@interface OPMKeyButtonView () <NSDraggingDestination>

@end

@implementation OPMKeyButtonView

- (id)initWithFrame:(NSRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        [self registerForDraggedTypes:[[NSImage imageTypes] arrayByAddingObject:NSPasteboardTypeFileURL]];
        // Initialization code here.
    }
    return self;
}

- (void)drawRect:(NSRect)dirtyRect
{
    [super drawRect:dirtyRect];
    
    // Drawing code here.
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event
{
    /*------------------------------------------------------
     accept activation click as click in window
     --------------------------------------------------------*/
    //so source doesn't have to be the active window
    return YES;
}

- (void)rightMouseDown:(NSEvent *)event
{
    if (self.menu) {
        [NSMenu popUpContextMenu:self.menu withEvent:event forView:self];
    }
}

- (BOOL)performDragOperation:(id <NSDraggingInfo>)sender
{
    /*------------------------------------------------------
     method that should handle the drop data
     --------------------------------------------------------*/
    if ([sender draggingSource] != self) {
        //set the image using the best representation we can get from the pasteboard
        NSPasteboard *pasteboard = [sender draggingPasteboard];
        NSImage *newImage = nil;
        if ([NSImage canInitWithPasteboard:pasteboard]) {
            newImage = [[NSImage alloc] initWithPasteboard:pasteboard];
        } else {
            NSURL *fileURL = [NSURL URLFromPasteboard:pasteboard];
            if (fileURL.isFileURL) {
                newImage = [[NSImage alloc] initWithContentsOfURL:fileURL];
            }
        }
        if (newImage) {
            self.image = newImage;
            [NSApp sendAction:self.action to:self.target from:self];
            return YES;
        }
    }
    return NO;
}

- (BOOL)prepareForDragOperation:(id <NSDraggingInfo>)sender
{
    /*------------------------------------------------------
     method to determine if we can accept the drop
     --------------------------------------------------------*/
    //finished with the drag so remove any highlighting
    
    //check to see if we can accept the data
    NSPasteboard *pasteboard = [sender draggingPasteboard];
    NSURL *fileURL = [NSURL URLFromPasteboard:pasteboard];
    return [NSImage canInitWithPasteboard:pasteboard] || fileURL.isFileURL;
}

- (NSDragOperation)draggingEntered:(id <NSDraggingInfo>)sender
{
    /*------------------------------------------------------
     method called whenever a drag enters our drop zone
     --------------------------------------------------------*/
    
    // Check if the pasteboard contains image data and source/user wants it copied
    NSPasteboard *pasteboard = [sender draggingPasteboard];
    NSURL *fileURL = [NSURL URLFromPasteboard:pasteboard];
    if (([NSImage canInitWithPasteboard:pasteboard] || fileURL.isFileURL) &&
        [sender draggingSourceOperationMask] &
        NSDragOperationCopy ) {
        
        [self setNeedsDisplay: YES];
        
        /* When an image from one window is dragged over another, we want to resize the dragging item to
         * preview the size of the image as it would appear if the user dropped it in. */
        [sender enumerateDraggingItemsWithOptions:NSDraggingItemEnumerationConcurrent
                                          forView:self
                                          classes:[NSArray arrayWithObject:[NSPasteboardItem class]]
                                    searchOptions:@{}
                                       usingBlock:^(NSDraggingItem *draggingItem, NSInteger idx, BOOL *stop) {
                                           
                                           /* Only resize a fragging item if it originated from one of our windows.  To do this,
                                            * we declare a custom UTI that will only be assigned to dragging items we created.  Here
                                            * we check if the dragging item can represent our custom UTI.  If it can't we stop. */
                                           if ( ![[[draggingItem item] types] containsObject:@"org.oltica.optimus"] ) {
                                               
                                               *stop = YES;
                                               
                                           } else {
                                               /* In order for the dragging item to actually resize, we have to reset its contents.
                                                * The frame is going to be the destination view's bounds.  (Coordinates are local
                                                * to the destination view here).
                                                * For the contents, we'll grab the old contents and use those again.  If you wanted
                                                * to perform other modifications in addition to the resize you could do that here. */
                                               [draggingItem setDraggingFrame:self.bounds contents:[[[draggingItem imageComponents] objectAtIndex:0] contents]];
                                           }
                                       }];
        
        //accept data as a copy operation
        return NSDragOperationCopy;
    }
    
    return NSDragOperationNone;
}

- (void)mouseDown:(NSEvent*)event
{
    [[NSNotificationCenter defaultCenter] postNotificationName:OPMKeyboardKeySelectedNotification
                                                        object:self
                                                      userInfo:@{@"key": @(self.tag)}];
}

@end
