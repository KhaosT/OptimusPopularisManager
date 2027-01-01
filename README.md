# Optimus Popularis Manager

Optimus Popularis Manager is a macOS app for arranging images on the
Optimus Popularis keyboard's key displays. It also provides per-application
image profiles and a local editor for 32-step macro definitions.

> **Important:** GIFs and videos are currently imported as a single still
> frame. Macro definitions are saved on the Mac and are not yet sent to the
> keyboard. Animated playback and on-device macros need verification against
> the physical keyboard and its firmware protocol.

## What the app can do

- Show a visual layout of the keyboard's 78 display keys.
- Set a key image by dragging an image onto the key.
- Import PNG, JPEG, GIF, TIFF, BMP, HEIC, MOV, MP4, or M4V from a key's
  right-click menu. GIFs use their first frame; videos use a frame at the
  beginning. The image is fitted to the display without stretching and
  converted to the keyboard's pixel format.
- Create an image profile for an installed application and switch profiles
  manually or automatically when the active application changes.
- Edit a macro definition for a key, enter steps manually, or record keyboard
  shortcuts while the recorder is focused. The editor allows up to 32 lines.
- Adjust keyboard brightness from the main keyboard window.

Images and macro definitions are stored locally under:

```text
~/Library/Application Support/OptimusPopularisManager/Profiles/
```

Each application profile uses its application bundle identifier as its folder
name. The default profile uses `__default__`.

### Macro step format and current limits

Enter one action per line in the macro editor:

```text
KEY:⌘S
TEXT:Example text
WAIT:250
```

The editor can record key presses and modifier keys into `KEY:` lines. These
definitions are drafts stored on the Mac only: this version does not execute
them or program them into the keyboard. Do not rely on them for live work until
the device protocol has been tested.

## Requirements

- macOS 11 or later; the project supports Apple silicon Macs.
- Xcode (including Command Line Tools) to build locally.
- Optimus Popularis keyboard for testing device communication. The app can
  launch without the keyboard connected.

The app looks for a mounted volume containing a `VOPTIMUS` directory; it does
not require the volume to have a particular name.

## Build and run with Xcode

1. Clone the repository and open `OptimusPopularisManager.xcodeproj` in Xcode.
2. Select the shared **OptimusPopularisManager** scheme and **My Mac** as the
   run destination.
3. Choose **Product → Build** (`⌘B`) or **Product → Run** (`⌘R`).
4. To run the unit tests, choose **Product → Test** (`⌘U`).

The project has no third-party package dependencies. The minimum deployment
target is macOS 11.

### Build from Terminal

From the repository root, build a Release app bundle:

```sh
xcodebuild \
  -project OptimusPopularisManager.xcodeproj \
  -scheme OptimusPopularisManager \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  build
```

The app bundle will be at:

```text
build/Build/Products/Release/OptimusPopularisManager.app
```

To run the tests on the current Mac:

```sh
xcodebuild \
  -project OptimusPopularisManager.xcodeproj \
  -scheme OptimusPopularisManager \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  test
```

## Download a CI build

The **macOS app build** GitHub Actions workflow builds the Release app, runs
the test scheme, opens the app briefly as a launch check, and uploads
`OptimusPopularisManager-macOS.zip`.

1. Open the repository's **Actions** tab.
2. Select a successful **macOS app build** run for the branch or pull request
   you want to test.
3. Download the `OptimusPopularisManager-macOS` artifact and unzip it.
4. Open `OptimusPopularisManager.app`. For a test build that macOS has not
   verified, use Finder's **Control-click → Open** flow if Gatekeeper asks for
   confirmation.

These are development artifacts, not signed/notarized release installers.

## First use

1. Connect the keyboard and wait for its storage volume to appear in Finder.
2. Launch the app. The single keyboard window opens even when the device is
    disconnected; its status shows whether storage is available. Device actions
    such as brightness and writing key images need the connected keyboard.
3. Drag an image onto a key, or right-click a key and choose **Import image,
   GIF, or video (first frame)…**.
4. Add an application profile with **Add app profile…**. Select a profile in
   the menu, or enable **Switch with active app** to switch profiles when
   focus changes to another application.
5. Right-click a key and choose **Edit Macro…** to create or record a local
   macro definition.

When the keyboard is disconnected, you can still try the app's local UI,
profiles, and macro editor, but changes cannot be written to the device.
Device writes, brightness commands, frame appearance/orientation, and macro
transfer still need to be tested with the physical keyboard. In particular,
GIF/video import only writes a static image; it does not animate the display.

## Current limitations and follow-up

- No animated GIF/video playback or animation effects are written to the
  keyboard. First-frame import is the safe static fallback until the firmware
  protocol and display update rate are confirmed.
- Macro definitions are not transmitted to or executed by the keyboard yet.
  Confirm its supported 32-step format before relying on macros.
- Test storage detection, image updates, brightness, and macros with the
  physical keyboard on the target macOS release and Apple silicon hardware.
