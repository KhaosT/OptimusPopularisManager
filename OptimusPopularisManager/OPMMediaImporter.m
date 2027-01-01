//
//  OPMMediaImporter.m
//  OptimusPopularisManager
//

#import "OPMMediaImporter.h"
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>

static NSError *OPMMediaImporterError(NSString *description)
{
    return [NSError errorWithDomain:@"org.oltica.OptimusPopularisManager.MediaImporter"
                               code:1
                           userInfo:@{NSLocalizedDescriptionKey: description}];
}

@implementation OPMMediaImporter

+ (NSImage *)imageForMediaAtURL:(NSURL *)url error:(NSError **)error
{
    if (!url.isFileURL) {
        if (error) {
            *error = OPMMediaImporterError(@"Select a local image, GIF, or video file.");
        }
        return nil;
    }

    NSString *extension = url.pathExtension.lowercaseString;
    if ([extension isEqualToString:@"gif"]) {
        return [self firstGIFFrameAtURL:url error:error];
    }
    if ([@[@"mov", @"mp4", @"m4v"] containsObject:extension]) {
        return [self firstVideoFrameAtURL:url error:error];
    }

    NSImage *image = [[NSImage alloc] initWithContentsOfURL:url];
    if (!image && error) {
        *error = OPMediaImporterError(@"The selected file is not a readable image, GIF, or supported video.");
    }
    return image;
}

+ (NSImage *)firstGIFFrameAtURL:(NSURL *)url error:(NSError **)error
{
    CGImageSourceRef imageSource = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!imageSource) {
        if (error) {
            *error = OPMediaImporterError(@"The GIF could not be opened.");
        }
        return nil;
    }

    CGImageRef frame = CGImageSourceCreateImageAtIndex(imageSource, 0, NULL);
    CFRelease(imageSource);
    if (!frame) {
        if (error) {
            *error = OPMediaImporterError(@"The GIF does not contain a readable frame.");
        }
        return nil;
    }

    NSImage *image = [[NSImage alloc] initWithCGImage:frame size:NSZeroSize];
    CGImageRelease(frame);
    return image;
}

+ (NSImage *)firstVideoFrameAtURL:(NSURL *)url error:(NSError **)error
{
    AVAsset *asset = [AVURLAsset URLAssetWithURL:url options:nil];
    AVAssetImageGenerator *imageGenerator = [AVAssetImageGenerator assetImageGeneratorWithAsset:asset];
    imageGenerator.appliesPreferredTrackTransform = YES;
    imageGenerator.maximumSize = NSMakeSize(1364, 103);

    NSError *frameError = nil;
    CMTime frameTime = CMTimeMake(0, 600);
    CGImageRef frame = [imageGenerator copyCGImageAtTime:frameTime actualTime:NULL error:&frameError];
    if (!frame) {
        if (error) {
            *error = frameError ?: OPMediaImporterError(@"A frame could not be decoded from the video.");
        }
        return nil;
    }

    NSImage *image = [[NSImage alloc] initWithCGImage:frame size:NSZeroSize];
    CGImageRelease(frame);
    return image;
}

@end
