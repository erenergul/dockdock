# DockDock

[Türkçe](../README.md)

DockDock is an open-source macOS dock built with SwiftUI and AppKit. Set up a different workspace for each display without changing the system Dock.

![DockDock in the Pixel theme](dockdock-pixel.gif)

## Features

- Pin apps, folders, files and links to workspaces. Press Control–Option–W to switch between them.
- See the task title and current track below the MacBook camera. An animated bar shows activity. When the task ends, the Island briefly shows its outcome. Use the menu bar on displays without a notch.
- Track Codex, Antigravity and Claude Code tasks and remaining quotas when available.
- Preview open windows, switch between them and snap them to either side of the screen.
- Connect Apple Music or Spotify to control playback.
- Access your calendar, reminders, notes, Pomodoro timer, file shelf and clipboard history.
- Choose from 26 widgets or build custom shortcut groups, countdowns, world clocks and system monitors.
- Customize each workspace with 14 themes, icon packs and three panel opening styles.

## Build

Requires macOS 14 or later and Xcode 16 or later.

```sh
git clone https://github.com/erenergul/dockdock.git
cd dockdock
Scripts/build.sh
open dist/DockDock.app
```

## Privacy

Window previews use Screen Recording. Accessibility enables individual window actions. Player controls may require Automation. Enable calendar and reminder access only if you use those integrations.

Active task titles can appear on screen. Before sharing your display, hide titles in Island settings and disable the corresponding Dock widgets. Clipboard history is off by default. If enabled, it keeps up to 20 items in memory. Notes and local tasks are stored as plain text. Weather sends the selected city and coordinates to Open-Meteo. Market charts send the selected symbol and period to Yahoo Finance.

[Report an issue](https://github.com/erenergul/dockdock/issues/new/choose) · [GPL-3.0-only](../LICENSE)
