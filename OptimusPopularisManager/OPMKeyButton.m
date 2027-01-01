//
//  OPMKeyButton.m
//  OptimusPopularisManager
//
//  Created by Khaos Tian on 2/4/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import "OPMKeyButton.h"
#import "OPMUpdateQueue.h"
#import "OPMDeviceManager.h"
#import <math.h>
#import <string.h>

@interface OPMKeyButton (){
    OPMPlugin    *_plugin;
    NSSize       _size;
    NSString     *_currentText;
    NSImage      *_currentImage;
    
    NSInteger    _dataSize;
    NSUInteger   _imageUpdateGeneration;
}

- (void)setImage:(NSImage *)newImage writeToDevice:(BOOL)writeToDevice;

@property (readwrite,nonatomic) NSInteger index;

@end

@implementation OPMKeyButton

-(OPMKeyButton *)initWithButtonIndex:(NSInteger)index size:(NSSize)size dataSize:(NSInteger)dataSize
{
    if (self = [super init]) {
        _index = index;
        _size = size;
        _dataSize = dataSize;
    }
    return self;
}

-(void)setDisplayPlugin:(OPMPlugin *)plugin
{
    if (_plugin) {
        [_plugin deactivate];
    }
    _plugin = plugin;
    [_plugin activate];
}

-(void)setText:(NSString *)text
{
    _currentText = text;
    NSImage *image = [[NSImage alloc]initWithSize:_size];
    [image lockFocus];
    //// Abstracted Attributes
    NSString* textContent = text;
    NSFont* font = [NSFont boldSystemFontOfSize: 20];
    
    //// Text Drawing
    NSRect textRect = NSMakeRect(0, 0, _size.width, _size.height);
    NSBezierPath* textPath = [NSBezierPath bezierPathWithRect: textRect];
    [[NSColor blackColor] setFill];
    [textPath fill];
    NSMutableParagraphStyle* textStyle = [[NSMutableParagraphStyle defaultParagraphStyle] mutableCopy];
    [textStyle setAlignment: NSTextAlignmentCenter];
    
    NSDictionary* textFontAttributes = [NSDictionary dictionaryWithObjectsAndKeys:
                                        font, NSFontAttributeName,
                                        [NSColor whiteColor], NSForegroundColorAttributeName,
                                        textStyle, NSParagraphStyleAttributeName, nil];
    CGFloat fontHeight = font.pointSize;
    CGFloat yOffset = (textRect.size.height - fontHeight) / 2.0;
    textRect = CGRectMake(0, yOffset, textRect.size.width, fontHeight+6.0);
    
    [textContent drawInRect: NSOffsetRect(textRect, 0, 1) withAttributes: textFontAttributes];
    [image unlockFocus];
    [self setImageLocally:image];
}

-(NSImage *)currentImage
{
    return _currentImage;
}

-(void)setImage:(NSImage *)newImage
{
    [self setImage:newImage writeToDevice:YES];
}

- (void)setImageLocally:(NSImage *)newImage
{
    [self setImage:newImage writeToDevice:NO];
}

- (void)setImage:(NSImage *)newImage writeToDevice:(BOOL)writeToDevice
{
    if (!newImage) {
        return;
    }
    NSUInteger generation;
    @synchronized (self) {
        _currentImage = newImage;
        generation = ++_imageUpdateGeneration;
    }
    if (!writeToDevice) {
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSImage *image = [self prepareImageForDisplay:newImage size:self->_size];
        NSError *encodingError = nil;
        NSData *imageData = [self deviceDataForImage:image error:&encodingError];
        if (!imageData) {
            NSLog(@"Could not encode key %ld image: %@", (long)self->_index, encodingError);
            return;
        }

        [[OPMUpdateQueue sharedQueue]addOperationWithBlock:^{
            @synchronized (self) {
                if (generation != self->_imageUpdateGeneration) {
                    return;
                }
            }
            NSError *error = nil;
            NSString *relativePath = [NSString stringWithFormat:@"dynamic/%03ld.sys", (long)self->_index];
            if (![OPMDeviceManager writeData:imageData toRelativePath:relativePath error:&error] &&
                ![error.domain isEqualToString:OPMDeviceManagerErrorDomain]) {
                NSLog(@"Could not update key %ld: %@", (long)self->_index, error);
            }
        }];
    });
}

- (NSImage*)prepareImageForDisplay:(NSImage *)sourceImage size:(NSSize)size
{
    NSRect targetFrame = NSMakeRect(0, 0, size.width, size.height);
    NSImage* targetImage = nil;
    
    NSImageRep *sourceImageRep =
    [sourceImage bestRepresentationForRect:targetFrame
                                   context:nil
                                     hints:nil];

    NSSize sourceSize = sourceImageRep.size;
    if (sourceSize.width <= 0 || sourceSize.height <= 0) {
        sourceSize = size;
    }
    CGFloat scale = MIN(size.width / sourceSize.width, size.height / sourceSize.height);
    NSSize drawingSize = NSMakeSize(sourceSize.width * scale, sourceSize.height * scale);
    NSRect drawingRect = NSMakeRect((size.width - drawingSize.width) / 2.0,
                                    (size.height - drawingSize.height) / 2.0,
                                    drawingSize.width,
                                    drawingSize.height);
    
    targetImage = [[NSImage alloc] initWithSize:size];
    
    [targetImage lockFocus];
    [[NSColor whiteColor]setFill];
    NSRectFill(targetFrame);
    NSAffineTransform *rotation = [NSAffineTransform transform];
    [rotation translateXBy:size.width / 2.0 yBy:size.height / 2.0];
    [rotation rotateByDegrees:180.0];
    [rotation translateXBy:-size.width / 2.0 yBy:-size.height / 2.0];
    [rotation concat];
    [sourceImageRep drawInRect:drawingRect];
    [targetImage unlockFocus];
    
    return targetImage;
}

- (NSData *)deviceDataForImage:(NSImage *)image error:(NSError **)error
{
    NSInteger width = (NSInteger)lrint(_size.width);
    NSInteger height = (NSInteger)lrint(_size.height);
    if (!image || width <= 0 || height <= 0 || _dataSize <= 0) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileReadCorruptFileError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The key image or its display dimensions are invalid."}];
        }
        return nil;
    }

    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                       pixelsWide:width
                                                                       pixelsHigh:height
                                                                    bitsPerSample:8
                                                                  samplesPerPixel:3
                                                                         hasAlpha:NO
                                                                         isPlanar:NO
                                                                   colorSpaceName:NSDeviceRGBColorSpace
                                                                      bytesPerRow:0
                                                                     bitsPerPixel:24];
    if (!bitmap.bitmapData) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileReadUnknownError
                                     userInfo:@{NSLocalizedDescriptionKey: @"Could not allocate the keyboard image buffer."}];
        }
        return nil;
    }

    NSGraphicsContext *context = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
    [NSGraphicsContext saveGraphicsState];
    [NSGraphicsContext setCurrentContext:context];
    [[NSColor whiteColor] setFill];
    NSRectFill(NSMakeRect(0, 0, width, height));
    [image drawInRect:NSMakeRect(0, 0, width, height)
             fromRect:NSZeroRect
            operation:NSCompositingOperationSourceOver
             fraction:1.0
       respectFlipped:NO
                hints:nil];
    [context flushGraphics];
    [NSGraphicsContext restoreGraphicsState];

    NSUInteger rowBytes = (NSUInteger)width * 3;
    NSUInteger packedLength = rowBytes * (NSUInteger)height;
    if (packedLength > (NSUInteger)_dataSize) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                         code:NSFileWriteOutOfSpaceError
                                     userInfo:@{NSLocalizedDescriptionKey: @"The converted image is larger than the keyboard's image buffer."}];
        }
        return nil;
    }

    NSMutableData *deviceData = [NSMutableData dataWithLength:(NSUInteger)_dataSize];
    const unsigned char *bitmapBytes = bitmap.bitmapData;
    unsigned char *outputBytes = deviceData.mutableBytes;
    for (NSInteger row = 0; row < height; row++) {
        memcpy(outputBytes + ((NSUInteger)row * rowBytes),
               bitmapBytes + ((NSUInteger)row * bitmap.bytesPerRow),
               rowBytes);
    }
    return deviceData;
}

@end
