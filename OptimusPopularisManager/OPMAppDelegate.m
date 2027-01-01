//
//  OPMAppDelegate.m
//  OptimusPopularisManager
//

#import "OPMAppDelegate.h"
#import "OPMKeyboard.h"
#import "OPMKeyboardView.h"
#import "OPMProfileStore.h"
#import "OPMMacroEditorWindowController.h"
#import "OPMDeviceManager.h"
#import "OPMUpdateQueue.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static const CGFloat OPMProfileSidebarWidth = 190.0;
static const CGFloat OPMInspectorWidth = 350.0;

@interface OPMAppDelegate () <NSTableViewDataSource, NSTableViewDelegate, NSSplitViewDelegate> {
    OPMKeyboard *_keyboard;
    OPMKeyboardView *_keyboardView;
    OPMProfileStore *_profileStore;
    NSSplitView *_splitView;
    NSView *_profileSidebar;
    NSView *_keyboardPanel;
    NSView *_inspectorPanel;
    NSScrollView *_profileScrollView;
    NSTableView *_profileTableView;
    NSSegmentedControl *_inspectorTabs;
    NSScrollView *_inspectorScrollView;
    NSView *_inspectorContentView;
    NSTextField *_deviceStatusField;
    NSTextField *_keyboardTitleField;
    NSSlider *_brightnessSlider;
    NSTextField *_brightnessValueField;
    NSButton *_automaticProfileSwitchingButton;
    NSArray<NSDictionary<NSString *, NSString *> *> *_profiles;
    NSMutableArray<OPMMacroEditorWindowController *> *_macroEditorControllers;
    NSString *_selectedProfileBundleIdentifier;
    NSString *_lastActiveApplicationBundleIdentifier;
    NSInteger _selectedKeyIndex;
    BOOL _automaticSwitchingEnabled;
}

@end

@implementation OPMAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification
{
    _keyboard = [[OPMKeyboard alloc] initWithType:@"Popularis"];
    _keyboardView = [_keyboard keyboardView];
    _profileStore = [OPMProfileStore sharedStore];
    _macroEditorControllers = [NSMutableArray array];
    _selectedProfileBundleIdentifier = OPMDefaultProfileIdentifier;
    _selectedKeyIndex = 39;
    _automaticSwitchingEnabled = YES;

    [self buildConfiguratorWindow];
    [self rebuildProfileList];
    [self applySelectedProfile];
    [_keyboardView selectKeyIndex:_selectedKeyIndex];
    [self showInspectorTab:0];
    [self updateDeviceStatus];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardImageDidChange:)
                                                 name:OPMKeyboardImageDidChangeNotification
                                               object:_keyboardView];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(macroEditRequested:)
                                                 name:OPMKeyboardMacroEditRequestedNotification
                                               object:_keyboardView];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboardKeySelected:)
                                                 name:OPMKeyboardKeySelectedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(deviceWriteDidComplete:)
                                                 name:OPMDeviceWriteDidCompleteNotification
                                               object:nil];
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

- (void)buildConfiguratorWindow
{
    NSRect frame = _window.frame;
    frame.size = NSMakeSize(1380, 800);
    [_window setFrame:frame display:NO];
    _window.styleMask |= NSWindowStyleMaskResizable;
    _window.minSize = NSMakeSize(1220, 700);
    _window.title = @"Optimus Popularis Manager";

    NSView *rootView = [[NSView alloc] initWithFrame:_window.contentView.bounds];
    rootView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;

    _splitView = [[NSSplitView alloc] initWithFrame:rootView.bounds];
    _splitView.vertical = YES;
    _splitView.dividerStyle = NSSplitViewDividerStyleThin;
    _splitView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _splitView.delegate = self;
    [rootView addSubview:_splitView];

    CGFloat contentHeight = rootView.bounds.size.height;
    _profileSidebar = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, OPMProfileSidebarWidth, contentHeight)];
    _profileSidebar.autoresizingMask = NSViewHeightSizable;
    _profileSidebar.wantsLayer = YES;
    _profileSidebar.layer.backgroundColor = [NSColor windowBackgroundColor].CGColor;

    _keyboardPanel = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 840, contentHeight)];
    _keyboardPanel.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _keyboardPanel.wantsLayer = YES;
    _keyboardPanel.layer.backgroundColor = [NSColor controlBackgroundColor].CGColor;

    _inspectorPanel = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, OPMInspectorWidth, contentHeight)];
    _inspectorPanel.autoresizingMask = NSViewHeightSizable;
    _inspectorPanel.wantsLayer = YES;
    _inspectorPanel.layer.backgroundColor = [NSColor windowBackgroundColor].CGColor;

    [_splitView addSubview:_profileSidebar];
    [_splitView addSubview:_keyboardPanel];
    [_splitView addSubview:_inspectorPanel];
    [_splitView adjustSubviews];
    [_splitView setPosition:OPMProfileSidebarWidth ofDividerAtIndex:0];
    CGFloat secondDividerPosition = _splitView.bounds.size.width - OPMInspectorWidth - _splitView.dividerThickness;
    [_splitView setPosition:secondDividerPosition ofDividerAtIndex:1];
    [_window setContentView:rootView];

    [self buildProfileSidebar];
    [self buildKeyboardPanel];
    [self buildInspectorPanel];
}

- (BOOL)splitView:(NSSplitView *)splitView canCollapseSubview:(NSView *)subview
{
    return NO;
}

- (CGFloat)splitView:(NSSplitView *)splitView constrainMinCoordinate:(CGFloat)proposedMin ofSubviewAt:(NSInteger)dividerIndex
{
    if (dividerIndex == 0) {
        return OPMProfileSidebarWidth;
    }
    return OPMProfileSidebarWidth + 650.0;
}

- (CGFloat)splitView:(NSSplitView *)splitView constrainMaxCoordinate:(CGFloat)proposedMax ofSubviewAt:(NSInteger)dividerIndex
{
    if (dividerIndex == 0) {
        return proposedMax - OPMInspectorWidth - 650.0;
    }
    return proposedMax - OPMInspectorWidth;
}

- (NSTextField *)labelWithText:(NSString *)text frame:(NSRect)frame fontSize:(CGFloat)fontSize
{
    NSTextField *label = [[NSTextField alloc] initWithFrame:frame];
    label.stringValue = text;
    label.editable = NO;
    label.selectable = NO;
    label.bezeled = NO;
    label.drawsBackground = NO;
    label.font = [NSFont systemFontOfSize:fontSize];
    label.lineBreakMode = NSLineBreakByWordWrapping;
    return label;
}

- (NSButton *)buttonWithTitle:(NSString *)title frame:(NSRect)frame action:(SEL)action
{
    NSButton *button = [[NSButton alloc] initWithFrame:frame];
    button.title = title;
    button.bezelStyle = NSBezelStyleRounded;
    button.target = self;
    button.action = action;
    return button;
}

- (void)buildProfileSidebar
{
    CGFloat width = _profileSidebar.bounds.size.width;
    CGFloat height = _profileSidebar.bounds.size.height;
    NSTextField *title = [self labelWithText:@"Профили" frame:NSMakeRect(16, height - 30, width - 32, 24) fontSize:15];
    title.font = [NSFont boldSystemFontOfSize:15];
    title.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [_profileSidebar addSubview:title];

    _profileScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(8, 52, width - 16, height - 104)];
    _profileScrollView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _profileScrollView.hasVerticalScroller = YES;
    _profileScrollView.borderType = NSNoBorder;
    _profileTableView = [[NSTableView alloc] initWithFrame:_profileScrollView.contentView.bounds];
    _profileTableView.headerView = nil;
    _profileTableView.rowHeight = 32;
    _profileTableView.dataSource = self;
    _profileTableView.delegate = self;
    NSTableColumn *profileColumn = [[NSTableColumn alloc] initWithIdentifier:@"profile"];
    profileColumn.width = width - 28;
    profileColumn.resizingMask = NSTableColumnAutoresizingMask;
    [_profileTableView addTableColumn:profileColumn];
    _profileScrollView.documentView = _profileTableView;
    [_profileSidebar addSubview:_profileScrollView];

    NSButton *addButton = [self buttonWithTitle:@"＋ Добавить приложение…"
                                          frame:NSMakeRect(12, 12, width - 24, 30)
                                         action:@selector(addApplicationProfile:)];
    addButton.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
    [_profileSidebar addSubview:addButton];
}

- (void)buildKeyboardPanel
{
    CGFloat width = _keyboardPanel.bounds.size.width;
    CGFloat height = _keyboardPanel.bounds.size.height;
    _keyboardTitleField = [self labelWithText:@"Основной" frame:NSMakeRect(18, height - 30, width - 36, 24) fontSize:15];
    _keyboardTitleField.font = [NSFont boldSystemFontOfSize:15];
    _keyboardTitleField.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [_keyboardPanel addSubview:_keyboardTitleField];

    _deviceStatusField = [self labelWithText:@"" frame:NSMakeRect(18, height - 64, width - 158, 28) fontSize:12];
    _deviceStatusField.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [_keyboardPanel addSubview:_deviceStatusField];

    NSButton *retryButton = [self buttonWithTitle:@"Отправить всё"
                                            frame:NSMakeRect(width - 142, height - 66, 128, 28)
                                           action:@selector(scanForKeyboard:)];
    retryButton.toolTip = @"Повторно отправить раскладку и изображения текущего профиля на носитель клавиатуры.";
    retryButton.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin;
    [_keyboardPanel addSubview:retryButton];

    NSTextField *layerHint = [self labelWithText:@"Слои модификаторов пока не поддерживаются"
                                           frame:NSMakeRect(18, height - 100, width - 36, 22)
                                        fontSize:11];
    layerHint.textColor = [NSColor secondaryLabelColor];
    layerHint.alignment = NSTextAlignmentCenter;
    layerHint.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [_keyboardPanel addSubview:layerHint];

    NSScrollView *keyboardScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(12, 52, width - 24, height - 170)];
    keyboardScrollView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    keyboardScrollView.hasHorizontalScroller = YES;
    keyboardScrollView.hasVerticalScroller = YES;
    keyboardScrollView.borderType = NSNoBorder;
    keyboardScrollView.drawsBackground = NO;
    _keyboardView.frame = NSMakeRect(0, 0, 804, 512);
    keyboardScrollView.documentView = _keyboardView;
    [_keyboardPanel addSubview:keyboardScrollView];

    NSTextField *brightnessLabel = [self labelWithText:@"Яркость"
                                                 frame:NSMakeRect(18, 16, 60, 20)
                                              fontSize:12];
    [_keyboardPanel addSubview:brightnessLabel];

    _brightnessSlider = [[NSSlider alloc] initWithFrame:NSMakeRect(84, 14, width - 148, 24)];
    _brightnessSlider.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
    _brightnessSlider.minValue = 0;
    _brightnessSlider.maxValue = 100;
    _brightnessSlider.integerValue = 50;
    _brightnessSlider.continuous = NO;
    _brightnessSlider.target = self;
    _brightnessSlider.action = @selector(updateBrightness:);
    [_keyboardPanel addSubview:_brightnessSlider];

    _brightnessValueField = [self labelWithText:@"50%" frame:NSMakeRect(width - 58, 16, 44, 20) fontSize:12];
    _brightnessValueField.alignment = NSTextAlignmentRight;
    _brightnessValueField.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
    [_keyboardPanel addSubview:_brightnessValueField];
}

- (void)buildInspectorPanel
{
    CGFloat width = _inspectorPanel.bounds.size.width;
    CGFloat height = _inspectorPanel.bounds.size.height;
    _inspectorTabs = [[NSSegmentedControl alloc] initWithFrame:NSMakeRect(8, height - 40, width - 16, 30)];
    _inspectorTabs.segmentCount = 5;
    NSArray<NSString *> *titles = @[@"Клавиша", @"Тема", @"Полоса", @"Профиль", @"Макрос"];
    CGFloat segmentWidths[] = {84, 50, 60, 72, 68};
    for (NSInteger index = 0; index < titles.count; index++) {
        [_inspectorTabs setLabel:titles[index] forSegment:index];
        [_inspectorTabs setWidth:segmentWidths[index] forSegment:index];
    }
    _inspectorTabs.segmentStyle = NSSegmentStyleRounded;
    [_inspectorTabs setToolTip:@"Настройка темы пока недоступна" forSegment:1];
    [_inspectorTabs setToolTip:@"Настройка полосы пока недоступна" forSegment:2];
    _inspectorTabs.selectedSegment = 0;
    _inspectorTabs.target = self;
    _inspectorTabs.action = @selector(inspectorTabChanged:);
    _inspectorTabs.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [_inspectorPanel addSubview:_inspectorTabs];

    _inspectorScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, width, height - 34)];
    _inspectorScrollView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _inspectorScrollView.hasVerticalScroller = YES;
    _inspectorScrollView.borderType = NSNoBorder;
    _inspectorContentView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, width - 16, 720)];
    _inspectorContentView.autoresizingMask = NSViewWidthSizable;
    _inspectorScrollView.documentView = _inspectorContentView;
    [_inspectorPanel addSubview:_inspectorScrollView];
}

- (void)rebuildProfileList
{
    NSMutableArray *profiles = [NSMutableArray arrayWithObject:@{
        @"bundleIdentifier": OPMDefaultProfileIdentifier,
        @"displayName": @"Основной"
    }];
    [profiles addObjectsFromArray:[_profileStore profiles]];
    _profiles = [profiles copy];
    [_profileTableView reloadData];

    NSUInteger selectedRow = [_profiles indexOfObjectPassingTest:^BOOL(NSDictionary<NSString *,NSString *> *profile, NSUInteger idx, BOOL *stop) {
        return [profile[@"bundleIdentifier"] isEqualToString:self->_selectedProfileBundleIdentifier];
    }];
    if (selectedRow != NSNotFound) {
        [_profileTableView selectRowIndexes:[NSIndexSet indexSetWithIndex:selectedRow] byExtendingSelection:NO];
    }
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView
{
    return _profiles.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row
{
    NSTextField *cell = [tableView makeViewWithIdentifier:@"ProfileCell" owner:self];
    if (!cell) {
        cell = [NSTextField labelWithString:@""];
        cell.identifier = @"ProfileCell";
        cell.lineBreakMode = NSLineBreakByTruncatingTail;
    }
    cell.stringValue = _profiles[row][@"displayName"];
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification
{
    NSInteger row = _profileTableView.selectedRow;
    if (row < 0 || row >= (NSInteger)_profiles.count) {
        return;
    }
    NSString *bundleIdentifier = _profiles[row][@"bundleIdentifier"];
    if (![bundleIdentifier isEqualToString:_selectedProfileBundleIdentifier]) {
        _automaticSwitchingEnabled = NO;
        _selectedProfileBundleIdentifier = bundleIdentifier;
        [self applySelectedProfile];
    }
}

- (void)applySelectedProfile
{
    _keyboardTitleField.stringValue = [self selectedProfileName];
    [_keyboard resetButtonImages];
    for (NSInteger key = 1; key <= 78; key++) {
        NSImage *image = [_profileStore imageForKey:key bundleIdentifier:_selectedProfileBundleIdentifier];
        if (image) {
            [_keyboard updateButton:[NSString stringWithFormat:@"%ld", (long)key] withImage:image];
        }
    }
    [_keyboardView refreshImages];
    [self refreshInspector];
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
    panel.prompt = @"Добавить профиль";
    if ([panel runModal] != NSModalResponseOK || !panel.URL) {
        return;
    }

    NSError *error = nil;
    if (![_profileStore registerApplicationAtURL:panel.URL error:&error]) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Не удалось добавить профиль приложения";
        alert.informativeText = error.localizedDescription ?: @"Выбранное приложение нельзя добавить.";
        [alert runModal];
        return;
    }

    _selectedProfileBundleIdentifier = [NSBundle bundleWithURL:panel.URL].bundleIdentifier;
    [self rebuildProfileList];
    [self applySelectedProfile];
    _automaticSwitchingEnabled = YES;
    _automaticProfileSwitchingButton.state = NSControlStateValueOn;
}

- (IBAction)automaticProfileSwitchingChanged:(NSButton *)sender
{
    _automaticSwitchingEnabled = sender.state == NSControlStateValueOn;
    if (_automaticSwitchingEnabled && _lastActiveApplicationBundleIdentifier.length) {
        [self selectProfileForBundleIdentifier:_lastActiveApplicationBundleIdentifier];
    }
}

- (void)selectProfileForBundleIdentifier:(NSString *)bundleIdentifier
{
    if (!bundleIdentifier.length) {
        return;
    }
    BOOL profileExists = [_profiles indexOfObjectPassingTest:^BOOL(NSDictionary<NSString *,NSString *> *profile, NSUInteger idx, BOOL *stop) {
        return [profile[@"bundleIdentifier"] isEqualToString:bundleIdentifier];
    }] != NSNotFound;
    NSString *profileIdentifier = profileExists ? bundleIdentifier : OPMDefaultProfileIdentifier;
    if ([profileIdentifier isEqualToString:_selectedProfileBundleIdentifier]) {
        return;
    }
    _selectedProfileBundleIdentifier = profileIdentifier;
    [self rebuildProfileList];
    [self applySelectedProfile];
}

- (void)applicationDidActivate:(NSNotification *)notification
{
    NSRunningApplication *application = notification.userInfo[NSWorkspaceApplicationKey];
    if ([application.bundleIdentifier isEqualToString:[[NSBundle mainBundle] bundleIdentifier]]) {
        return;
    }
    _lastActiveApplicationBundleIdentifier = application.bundleIdentifier;
    if (_automaticSwitchingEnabled) {
        [self selectProfileForBundleIdentifier:application.bundleIdentifier];
    }
}

- (void)deviceMountChanged:(NSNotification *)notification
{
    [self updateDeviceStatus];
}

- (IBAction)scanForKeyboard:(id)sender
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
    _deviceStatusField.stringValue = connected
        ? @"Найден том VOPTIMUS. Можно отправлять файлы; подтверждение экрана недоступно."
        : @"Том VOPTIMUS не найден. Подключите клавиатуру и нажмите «Отправить всё».";
    _deviceStatusField.textColor = connected ? [NSColor systemGreenColor] : [NSColor secondaryLabelColor];
    _brightnessSlider.enabled = connected;
}

- (void)deviceWriteDidComplete:(NSNotification *)notification
{
    NSString *path = notification.userInfo[OPMDeviceWritePathKey];
    NSError *error = notification.userInfo[OPMDeviceWriteErrorKey];
    if (error) {
        _deviceStatusField.stringValue = [NSString stringWithFormat:@"Не удалось записать %@: %@",
                                                                    path ?: @"файл",
                                                                    error.localizedDescription];
        _deviceStatusField.textColor = [NSColor systemRedColor];
        return;
    }

    _deviceStatusField.stringValue = [NSString stringWithFormat:@"Запись на том VOPTIMUS успешна: %@.",
                                                                path ?: @"файл"];
    _deviceStatusField.textColor = [NSColor systemGreenColor];
}

- (IBAction)updateBrightness:(NSSlider *)sender
{
    NSInteger brightness = sender.integerValue;
    _brightnessValueField.stringValue = [NSString stringWithFormat:@"%ld%%", (long)brightness];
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

- (void)keyboardKeySelected:(NSNotification *)notification
{
    NSInteger keyIndex = [notification.userInfo[@"key"] integerValue];
    if (keyIndex < 1 || keyIndex > 78) {
        return;
    }
    _selectedKeyIndex = keyIndex;
    [_keyboardView selectKeyIndex:keyIndex];
    [self refreshInspector];
}

- (IBAction)inspectorTabChanged:(NSSegmentedControl *)sender
{
    [self showInspectorTab:sender.selectedSegment];
}

- (void)showInspectorTab:(NSInteger)tab
{
    [_inspectorContentView.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)];
    CGFloat width = _inspectorContentView.bounds.size.width;
    if (tab == 0) {
        [self showKeyInspectorWithWidth:width];
    } else if (tab == 1 || tab == 2) {
        NSString *section = tab == 1 ? @"Темы оформления" : @"Полосы дисплея";
        [self showUnavailableInspector:section width:width];
    } else if (tab == 3) {
        [self showProfileInspectorWithWidth:width];
    } else {
        [self showMacroInspectorWithWidth:width];
    }
}

- (void)refreshInspector
{
    NSInteger selectedTab = _inspectorTabs.selectedSegment;
    [self showInspectorTab:selectedTab];
}

- (void)showUnavailableInspector:(NSString *)section width:(CGFloat)width
{
    NSTextField *title = [self labelWithText:section frame:NSMakeRect(16, 646, width - 32, 28) fontSize:16];
    title.font = [NSFont boldSystemFontOfSize:16];
    [_inspectorContentView addSubview:title];
    NSTextField *message = [self labelWithText:@"Этот раздел пока недоступен. Его элементы появятся после реализации поддержки в приложении."
                                         frame:NSMakeRect(16, 578, width - 32, 60)
                                      fontSize:13];
    message.textColor = [NSColor secondaryLabelColor];
    [_inspectorContentView addSubview:message];
}

- (void)showKeyInspectorWithWidth:(CGFloat)width
{
    NSTextField *title = [self labelWithText:[NSString stringWithFormat:@"Клавиша %ld", (long)_selectedKeyIndex]
                                      frame:NSMakeRect(16, 646, width - 32, 28)
                                   fontSize:17];
    title.font = [NSFont boldSystemFontOfSize:17];
    [_inspectorContentView addSubview:title];

    NSTextField *profile = [self labelWithText:[NSString stringWithFormat:@"Профиль: %@", [self selectedProfileName]]
                                        frame:NSMakeRect(16, 618, width - 32, 22)
                                     fontSize:12];
    profile.textColor = [NSColor secondaryLabelColor];
    [_inspectorContentView addSubview:profile];

    NSTextField *hint = [self labelWithText:@"Выберите клавишу на раскладке. Для изображения или макроса используйте кнопки ниже либо контекстное меню клавиши."
                                      frame:NSMakeRect(16, 548, width - 32, 62)
                                   fontSize:13];
    [_inspectorContentView addSubview:hint];

    NSButton *importButton = [self buttonWithTitle:@"Загрузить изображение…"
                                             frame:NSMakeRect(16, 498, width - 32, 32)
                                            action:@selector(importImageForSelectedKey:)];
    importButton.toolTip = @"Можно выбрать статичное изображение, GIF (первый кадр) или видео (кадр в начале).";
    [_inspectorContentView addSubview:importButton];

    NSButton *macroButton = [self buttonWithTitle:@"Настроить макрос…"
                                            frame:NSMakeRect(16, 452, width - 32, 32)
                                           action:@selector(openMacroEditor:)];
    [_inspectorContentView addSubview:macroButton];

    NSTextField *note = [self labelWithText:@"Изменения профиля сохраняются на этом Mac. Для передачи картинки клавиатура должна быть подключена."
                                      frame:NSMakeRect(16, 382, width - 32, 60)
                                   fontSize:11];
    note.textColor = [NSColor secondaryLabelColor];
    [_inspectorContentView addSubview:note];
}

- (void)showProfileInspectorWithWidth:(CGFloat)width
{
    NSTextField *title = [self labelWithText:@"Настройки профиля"
                                      frame:NSMakeRect(16, 646, width - 32, 28)
                                   fontSize:17];
    title.font = [NSFont boldSystemFontOfSize:17];
    [_inspectorContentView addSubview:title];

    NSTextField *name = [self labelWithText:[self selectedProfileName]
                                     frame:NSMakeRect(16, 608, width - 32, 24)
                                  fontSize:13];
    [_inspectorContentView addSubview:name];

    _automaticProfileSwitchingButton = [[NSButton alloc] initWithFrame:NSMakeRect(12, 556, width - 24, 28)];
    _automaticProfileSwitchingButton.buttonType = NSButtonTypeSwitch;
    _automaticProfileSwitchingButton.title = @"Переключать по активному приложению";
    _automaticProfileSwitchingButton.state = _automaticSwitchingEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _automaticProfileSwitchingButton.target = self;
    _automaticProfileSwitchingButton.action = @selector(automaticProfileSwitchingChanged:);
    [_inspectorContentView addSubview:_automaticProfileSwitchingButton];

    NSButton *addButton = [self buttonWithTitle:@"Добавить профиль приложения…"
                                          frame:NSMakeRect(16, 506, width - 32, 32)
                                         action:@selector(addApplicationProfile:)];
    [_inspectorContentView addSubview:addButton];

    NSTextField *note = [self labelWithText:@"Профиль хранит изображения клавиш отдельно для выбранного приложения. Для автоматического переключения приложение должно быть зарегистрировано здесь."
                                      frame:NSMakeRect(16, 418, width - 32, 74)
                                   fontSize:12];
    note.textColor = [NSColor secondaryLabelColor];
    [_inspectorContentView addSubview:note];
}

- (void)showMacroInspectorWithWidth:(CGFloat)width
{
    NSTextField *title = [self labelWithText:[NSString stringWithFormat:@"Макрос клавиши %ld", (long)_selectedKeyIndex]
                                      frame:NSMakeRect(16, 646, width - 32, 28)
                                   fontSize:17];
    title.font = [NSFont boldSystemFontOfSize:17];
    [_inspectorContentView addSubview:title];

    NSArray<NSString *> *steps = [_profileStore macroStepsForKey:_selectedKeyIndex
                                                 bundleIdentifier:_selectedProfileBundleIdentifier
                                                            error:nil];
    NSString *summary = steps.count
        ? [NSString stringWithFormat:@"Сохранено шагов: %lu из 32", (unsigned long)steps.count]
        : @"Для этой клавиши пока нет сохранённого макроса.";
    NSTextField *stepSummary = [self labelWithText:summary frame:NSMakeRect(16, 606, width - 32, 28) fontSize:12];
    [_inspectorContentView addSubview:stepSummary];

    NSButton *editButton = [self buttonWithTitle:@"Открыть редактор макроса…"
                                           frame:NSMakeRect(16, 556, width - 32, 32)
                                          action:@selector(openMacroEditor:)];
    [_inspectorContentView addSubview:editButton];

    NSTextField *warning = [self labelWithText:@"Макросы пока сохраняются только на Mac. Передача и выполнение клавиатурой ещё не поддерживаются."
                                         frame:NSMakeRect(16, 476, width - 32, 68)
                                      fontSize:12];
    warning.textColor = [NSColor secondaryLabelColor];
    [_inspectorContentView addSubview:warning];
}

- (NSString *)selectedProfileName
{
    if ([_selectedProfileBundleIdentifier isEqualToString:OPMDefaultProfileIdentifier]) {
        return @"Основной профиль";
    }
    for (NSDictionary<NSString *, NSString *> *profile in _profiles) {
        if ([profile[@"bundleIdentifier"] isEqualToString:_selectedProfileBundleIdentifier]) {
            return profile[@"displayName"];
        }
    }
    return @"Профиль приложения";
}

- (IBAction)importImageForSelectedKey:(id)sender
{
    [_keyboardView importMediaForKeyIndex:_selectedKeyIndex];
}

- (IBAction)openMacroEditor:(id)sender
{
    [self openMacroEditorForKey:_selectedKeyIndex];
}

- (void)macroEditRequested:(NSNotification *)notification
{
    NSInteger keyIndex = [notification.userInfo[@"key"] integerValue];
    [self keyboardKeySelected:[NSNotification notificationWithName:OPMKeyboardKeySelectedNotification
                                                            object:_keyboardView
                                                          userInfo:@{@"key": @(keyIndex)}]];
    [self openMacroEditorForKey:keyIndex];
}

- (void)openMacroEditorForKey:(NSInteger)keyIndex
{
    OPMMacroEditorWindowController *editor = [[OPMMacroEditorWindowController alloc]
                                               initWithKeyIndex:keyIndex
                                               bundleIdentifier:_selectedProfileBundleIdentifier
                                               profileStore:_profileStore];
    [_macroEditorControllers addObject:editor];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(macroEditorDidClose:)
                                                 name:NSWindowWillCloseNotification
                                               object:editor.window];
    [editor showWindow:nil];
}

- (void)macroEditorDidClose:(NSNotification *)notification
{
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                    name:NSWindowWillCloseNotification
                                                  object:notification.object];
    if (_inspectorTabs.selectedSegment == 4) {
        [self refreshInspector];
    }
}

@end
