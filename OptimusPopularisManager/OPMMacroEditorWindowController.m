//
//  OPMMacroEditorWindowController.m
//  OptimusPopularisManager
//

#import "OPMMacroEditorWindowController.h"
#import "OPMProfileStore.h"

@interface OPMMacroCaptureTextView : NSTextView

@property (nonatomic, assign, getter=isRecording) BOOL recording;
@property (nonatomic, copy) void (^recordedKeyHandler)(NSEvent *event);

@end

@implementation OPMMacroCaptureTextView

- (void)keyDown:(NSEvent *)event
{
    if (self.isRecording) {
        if (self.recordedKeyHandler) {
            self.recordedKeyHandler(event);
        }
        return;
    }
    [super keyDown:event];
}

@end

@interface OPMMacroEditorWindowController () <NSTextViewDelegate, NSWindowDelegate>

@property (nonatomic, assign) NSInteger keyIndex;
@property (nonatomic, copy) NSString *bundleIdentifier;
@property (nonatomic, strong) OPMProfileStore *profileStore;
@property (nonatomic, strong) OPMMacroCaptureTextView *stepsTextView;
@property (nonatomic, strong) NSButton *recordButton;
@property (nonatomic, strong) NSTextField *stepCountField;
@property (nonatomic, strong) NSButton *saveButton;
@property (nonatomic, strong) id localKeyMonitor;

- (void)appendRecordedEvent:(NSEvent *)event;
- (void)setRecording:(BOOL)recording;

@end

@implementation OPMMacroEditorWindowController

- (instancetype)initWithKeyIndex:(NSInteger)keyIndex
                 bundleIdentifier:(NSString *)bundleIdentifier
                      profileStore:(OPMProfileStore *)profileStore
{
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 560, 470)
                                                   styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    self = [super initWithWindow:window];
    if (self) {
        _keyIndex = keyIndex;
        _bundleIdentifier = [bundleIdentifier copy];
        _profileStore = profileStore;
        window.delegate = self;
        [self buildEditor];
        [self loadSteps];
    }
    return self;
}

- (void)buildEditor
{
    NSView *contentView = self.window.contentView;
    self.window.title = [NSString stringWithFormat:@"Macro for key %ld", (long)self.keyIndex];

    NSTextField *instructions = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 424, 520, 28)];
    instructions.stringValue = @"One action per line: KEY:⌘S, TEXT:hello, WAIT:250. Up to 32 steps.";
    instructions.editable = NO;
    instructions.bezeled = NO;
    instructions.drawsBackground = NO;
    instructions.font = [NSFont systemFontOfSize:12];
    [contentView addSubview:instructions];

    NSTextField *storageNote = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 406, 520, 16)];
    storageNote.stringValue = @"Saved on this Mac; sending macros to the keyboard needs hardware protocol verification.";
    storageNote.editable = NO;
    storageNote.bezeled = NO;
    storageNote.drawsBackground = NO;
    storageNote.font = [NSFont systemFontOfSize:11];
    storageNote.textColor = [NSColor secondaryLabelColor];
    [contentView addSubview:storageNote];

    NSScrollView *scrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(20, 82, 520, 310)];
    scrollView.hasVerticalScroller = YES;
    scrollView.borderType = NSBezelBorder;
    self.stepsTextView = [[OPMMacroCaptureTextView alloc] initWithFrame:scrollView.contentView.bounds];
    self.stepsTextView.minSize = NSMakeSize(0, 330);
    self.stepsTextView.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    self.stepsTextView.verticallyResizable = YES;
    self.stepsTextView.horizontallyResizable = NO;
    self.stepsTextView.autoresizingMask = NSViewWidthSizable;
    self.stepsTextView.textContainer.containerSize = NSMakeSize(scrollView.contentSize.width, CGFLOAT_MAX);
    self.stepsTextView.textContainer.widthTracksTextView = YES;
    self.stepsTextView.delegate = self;
    __weak typeof(self) weakSelf = self;
    self.stepsTextView.recordedKeyHandler = ^(NSEvent *event) {
        [weakSelf appendRecordedEvent:event];
    };
    scrollView.documentView = self.stepsTextView;
    [contentView addSubview:scrollView];

    self.stepCountField = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 42, 150, 22)];
    self.stepCountField.editable = NO;
    self.stepCountField.bezeled = NO;
    self.stepCountField.drawsBackground = NO;
    [contentView addSubview:self.stepCountField];

    self.recordButton = [[NSButton alloc] initWithFrame:NSMakeRect(190, 32, 170, 32)];
    self.recordButton.buttonType = NSButtonTypeToggle;
    self.recordButton.title = @"Record shortcuts";
    self.recordButton.bezelStyle = NSBezelStyleRounded;
    self.recordButton.target = self;
    self.recordButton.action = @selector(toggleRecording:);
    [contentView addSubview:self.recordButton];

    self.saveButton = [[NSButton alloc] initWithFrame:NSMakeRect(450, 32, 90, 32)];
    self.saveButton.title = @"Save";
    self.saveButton.bezelStyle = NSBezelStyleRounded;
    self.saveButton.keyEquivalent = @"\r";
    self.saveButton.target = self;
    self.saveButton.action = @selector(saveMacro:);
    [contentView addSubview:self.saveButton];
}

- (void)loadSteps
{
    NSError *error = nil;
    NSArray<NSString *> *steps = [self.profileStore macroStepsForKey:self.keyIndex
                                                    bundleIdentifier:self.bundleIdentifier
                                                               error:&error];
    if (error) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Could not load macro";
        alert.informativeText = error.localizedDescription;
        [alert runModal];
        return;
    }
    self.stepsTextView.string = [steps componentsJoinedByString:@"\n"];
    [self updateStepCount];
}

- (NSArray<NSString *> *)currentSteps
{
    NSMutableArray *steps = [NSMutableArray array];
    for (NSString *line in [self.stepsTextView.string componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *trimmedLine = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (trimmedLine.length > 0) {
            [steps addObject:trimmedLine];
        }
    }
    return steps;
}

- (void)updateStepCount
{
    NSUInteger count = [self currentSteps].count;
    self.stepCountField.stringValue = [NSString stringWithFormat:@"%lu / 32 steps", (unsigned long)count];
    self.stepCountField.textColor = count > 32 ? [NSColor systemRedColor] : [NSColor secondaryLabelColor];
    self.saveButton.enabled = count <= 32;
    if (count >= 32 && self.stepsTextView.isRecording) {
        [self setRecording:NO];
    }
}

- (void)textDidChange:(NSNotification *)notification
{
    [self updateStepCount];
}

- (IBAction)toggleRecording:(NSButton *)sender
{
    BOOL shouldRecord = sender.state == NSControlStateValueOn;
    [self setRecording:shouldRecord];
    if (shouldRecord) {
        [self.window makeFirstResponder:self.stepsTextView];
    }
}

- (void)setRecording:(BOOL)recording
{
    self.stepsTextView.recording = recording;
    self.recordButton.state = recording ? NSControlStateValueOn : NSControlStateValueOff;
    self.recordButton.title = recording ? @"Stop recording" : @"Record shortcuts";
    if (recording && !self.localKeyMonitor) {
        __weak typeof(self) weakSelf = self;
        self.localKeyMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) {
            OPMMacroEditorWindowController *strongSelf = weakSelf;
            if (strongSelf.stepsTextView.isRecording && event.window == strongSelf.window) {
                [strongSelf appendRecordedEvent:event];
                return nil;
            }
            return event;
        }];
    } else if (!recording && self.localKeyMonitor) {
        [NSEvent removeMonitor:self.localKeyMonitor];
        self.localKeyMonitor = nil;
    }
}

- (void)appendRecordedEvent:(NSEvent *)event
{
    if ([self currentSteps].count >= 32) {
        [self updateStepCount];
        return;
    }

    NSMutableString *keyDescription = [NSMutableString stringWithString:@"KEY:"];
    NSEventModifierFlags flags = event.modifierFlags;
    if (flags & NSEventModifierFlagControl) [keyDescription appendString:@"⌃"];
    if (flags & NSEventModifierFlagOption) [keyDescription appendString:@"⌥"];
    if (flags & NSEventModifierFlagShift) [keyDescription appendString:@"⇧"];
    if (flags & NSEventModifierFlagCommand) [keyDescription appendString:@"⌘"];

    NSString *key = event.charactersIgnoringModifiers;
    if ([key isEqualToString:@"\r"] || [key isEqualToString:@"\n"]) {
        key = @"Return";
    } else if ([key isEqualToString:@"\t"]) {
        key = @"Tab";
    } else if ([key isEqualToString:@"\x1b"]) {
        key = @"Escape";
    } else if ([key isEqualToString:@"\x7f"]) {
        key = @"Delete";
    } else if (key.length == 0) {
        key = [NSString stringWithFormat:@"KeyCode%u", event.keyCode];
    } else if ([key isEqualToString:@" "]) {
        key = @"Space";
    }
    [keyDescription appendString:key];

    NSString *text = self.stepsTextView.string ?: @"";
    NSString *separator = text.length > 0 && ![text hasSuffix:@"\n"] ? @"\n" : @"";
    self.stepsTextView.string = [text stringByAppendingFormat:@"%@%@\n", separator, keyDescription];
    [self.stepsTextView setSelectedRange:NSMakeRange(self.stepsTextView.string.length, 0)];
    [self updateStepCount];
}

- (IBAction)saveMacro:(id)sender
{
    [self setRecording:NO];
    NSArray<NSString *> *steps = [self currentSteps];
    if (steps.count > 32) {
        return;
    }

    NSError *error = nil;
    if (![self.profileStore saveMacroSteps:steps
                                    forKey:self.keyIndex
                          bundleIdentifier:self.bundleIdentifier
                                     error:&error]) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Could not save macro";
        alert.informativeText = error.localizedDescription ?: @"The macro could not be saved.";
        [alert runModal];
        return;
    }
    [self.window close];
}

- (void)windowDidLoad
{
    [super windowDidLoad];
}

- (void)windowWillClose:(NSNotification *)notification
{
    [self setRecording:NO];
}

@end
