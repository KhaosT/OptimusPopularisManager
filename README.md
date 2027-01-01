Optimus Popularis Manager
========

A modernized macOS manager for the Optimus Popularis keyboard.

## Requirements

- macOS 11 or later (including Apple silicon Macs)
- Xcode to build the application

## Profiles

Drag images onto keys to assign them to the selected profile. Profiles can be
associated with installed applications; enable **Switch with active app** to
switch profiles when the foreground application changes. Images and macros are
stored in the user's Application Support directory.

Right-click a key to edit its macro. The editor supports up to 32 lines, one
action per line (`KEY:`, `TEXT:`, or `WAIT:`), and can record shortcut key
presses while focused. Macro definitions are currently stored on the Mac; the
keyboard's macro transfer format still requires testing with the physical
device.

The keyboard drive is detected by finding a mounted volume containing the
`VOPTIMUS` directory, rather than relying on a particular volume name.