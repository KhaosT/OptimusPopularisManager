//
//  OptimusPopularisManagerTests.m
//  OptimusPopularisManagerTests
//
//  Created by Khaos Tian on 2/4/14.
//  Copyright (c) 2014 Oltica. All rights reserved.
//

#import <XCTest/XCTest.h>
#import "../OptimusPopularisManager/OPMKeyButton.h"
#import "../OptimusPopularisManager/OPMProfileStore.h"
#import "../OptimusPopularisManager/OPMMediaImporter.h"

@interface OptimusPopularisManagerTests : XCTestCase

@end

@implementation OptimusPopularisManagerTests

- (void)setUp
{
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown
{
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (NSString *)uniqueProfileIdentifier
{
    return [NSString stringWithFormat:@"org.oltica.tests.%@", [[[NSUUID UUID] UUIDString] lowercaseString]];
}

- (void)removeTestProfile:(NSString *)bundleIdentifier
{
    NSURL *applicationSupportURL = [[NSFileManager defaultManager] URLForDirectory:NSApplicationSupportDirectory
                                                                           inDomain:NSUserDomainMask
                                                                  appropriateForURL:nil
                                                                             create:NO
                                                                              error:nil];
    NSURL *profileURL = [[applicationSupportURL URLByAppendingPathComponent:@"OptimusPopularisManager" isDirectory:YES]
                         URLByAppendingPathComponent:@"Profiles" isDirectory:YES];
    profileURL = [profileURL URLByAppendingPathComponent:bundleIdentifier isDirectory:YES];
    [[NSFileManager defaultManager] removeItemAtURL:profileURL error:nil];
}

- (void)testMacroAcceptsExactly32Steps
{
    NSString *bundleIdentifier = [self uniqueProfileIdentifier];
    NSMutableArray<NSString *> *steps = [NSMutableArray array];
    for (NSUInteger index = 0; index < 32; index++) {
        [steps addObject:[NSString stringWithFormat:@"KEY:%lu", (unsigned long)index]];
    }

    NSError *error = nil;
    BOOL saved = [[OPMProfileStore sharedStore] saveMacroSteps:steps
                                                        forKey:1
                                              bundleIdentifier:bundleIdentifier
                                                         error:&error];

    XCTAssertTrue(saved, @"%@", error);
    XCTAssertEqual([[OPMProfileStore sharedStore] macroStepsForKey:1 bundleIdentifier:bundleIdentifier error:&error].count, 32u);
    XCTAssertNil(error);
    [self removeTestProfile:bundleIdentifier];
}

- (void)testMacroRejectsMoreThan32Steps
{
    NSString *bundleIdentifier = [self uniqueProfileIdentifier];
    NSMutableArray<NSString *> *steps = [NSMutableArray array];
    for (NSUInteger index = 0; index < 33; index++) {
        [steps addObject:[NSString stringWithFormat:@"KEY:%lu", (unsigned long)index]];
    }

    NSError *error = nil;
    BOOL saved = [[OPMProfileStore sharedStore] saveMacroSteps:steps
                                                        forKey:1
                                              bundleIdentifier:bundleIdentifier
                                                         error:&error];

    XCTAssertFalse(saved);
    XCTAssertNotNil(error);
    [self removeTestProfile:bundleIdentifier];
}

- (void)testMediaImporterRejectsRemoteURLs
{
    NSError *error = nil;
    NSImage *image = [OPMMediaImporter imageForMediaAtURL:[NSURL URLWithString:@"https://example.com/image.png"]
                                                    error:&error];

    XCTAssertNil(image);
    XCTAssertNotNil(error);
}

- (void)testDeviceImageDataHasFixedSizeAndZeroPadding
{
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(2, 2)
                                                         dataSize:16];
    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(2, 2)];
    [image lockFocus];
    [[NSColor redColor] setFill];
    NSRectFill(NSMakeRect(0, 0, 2, 2));
    [image unlockFocus];

    NSError *error = nil;
    NSData *data = [key deviceDataForImage:image error:&error];

    XCTAssertNotNil(data, @"%@", error);
    if (!data) {
        return;
    }
    XCTAssertEqual(data.length, 16u);
    const uint8_t *bytes = data.bytes;
    XCTAssertGreaterThan(bytes[0], 200);
    XCTAssertLessThan(bytes[1], 10);
    XCTAssertLessThan(bytes[2], 10);
    for (NSUInteger index = 12; index < data.length; index++) {
        XCTAssertEqual(bytes[index], 0);
    }
}

- (void)testDeviceImageDataRejectsBufferSmallerThanPixels
{
    OPMKeyButton *key = [[OPMKeyButton alloc] initWithButtonIndex:1
                                                             size:NSMakeSize(2, 2)
                                                         dataSize:11];
    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(2, 2)];

    NSError *error = nil;
    NSData *data = [key deviceDataForImage:image error:&error];

    XCTAssertNil(data);
    XCTAssertNotNil(error);
}

@end
