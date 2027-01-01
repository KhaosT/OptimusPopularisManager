Optimus Popularis Manager
========

A modernized macOS manager for the Optimus Popularis keyboard.

## Requirements

- macOS 11 or later (including Apple silicon Macs)
- Xcode to build the application

## Profiles

Drag images onto keys to assign them to the selected profile, or right-click a
key and import a still image, GIF, or MOV/MP4/M4V video. GIFs and videos are
currently converted to their first frame; that frame is scaled to fit the
display without stretching, converted to the keyboard's raw pixel format, and
saved as a static image. Profiles can be associated with installed
applications; enable **Switch with active app** to switch profiles when the
foreground application changes. Images and macros are stored in the user's
Application Support directory.

Right-click a key to edit its macro. The editor supports up to 32 lines, one
action per line (`KEY:`, `TEXT:`, or `WAIT:`), and can record shortcut key
presses while focused. Macro definitions are currently stored on the Mac; the
keyboard's macro transfer format still requires testing with the physical
device.

The keyboard drive is detected by finding a mounted volume containing the
`VOPTIMUS` directory, rather than relying on a particular volume name.

On-device animation and visual effects are not enabled yet. They depend on
whether the keyboard firmware supports changing frames and how quickly it can
accept them; this needs verification with the physical device.