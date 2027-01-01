<h1 align="center">DockDock</h1>

<p align="center">Give each Mac display and workspace its own Dock.</p>

![DockDock with the animated Pixel skyline](dockdock-pixel.gif)

<p align="center">
  <a href="../README.md">Türkçe</a> ·
  <a href="#build">Build</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="https://github.com/erenergul/dockdock/archive/refs/heads/main.zip">Download source</a>
</p>

## Widgets

Pick from 26 built-in widgets. Start a focus session, check the time in another city or see how much Codex quota remains.

<p align="center">
  <img src="gallery/focus.png" width="32%" alt="25-minute focus timer">
  <img src="gallery/clock.png" width="32%" alt="World clocks for Istanbul, London, New York and Tokyo">
  <img src="gallery/codex.png" width="32%" alt="Sample Codex tasks and remaining quota">
</p>

<p align="center">
  <img src="gallery/water.png" width="32%" alt="Daily water tracker">
  <img src="gallery/countdown.png" width="32%" alt="Custom deadline countdown">
  <img src="gallery/color.png" width="32%" alt="HEX color picker">
</p>

**Build your own widget.** Group project files and links, count down to a deadline, add a world clock or track CPU and memory usage together. The **Status** widget accepts progress updates from your own scripts.

<details>
<summary>Send a build update from Terminal</summary>

Create a Status card under **Widgets → New widget** and copy its sample command. The app accepts a status, a short message and an optional percentage. It never runs code from the card.

```sh
dockdock="/Applications/DockDock.app/Contents/MacOS/DockDock"
"$dockdock" --widget list
id="REPLACE_WITH_WIDGET_UUID"
"$dockdock" --widget "$id" running "Tests" 65
"$dockdock" --widget "$id" success "Passed" 100
```

</details>

## Themes

Choose a theme and icon pack for each workspace. Eight of the 15 themes include animated scenes.

With **Liquid Glass**, adjust the transparency of the Dock and its panels while keeping icons and text sharp.

<details>
<summary>Show the transparency slider</summary>

![Liquid Glass with transparency set to 68%](gallery/liquid-glass.png)

</details>

| Aurora | Blossom |
| :---: | :---: |
| ![Aurora](gallery/aurora.jpg) | ![Blossom](gallery/blossom.jpg) |
| **Vinyl** | **Eclipse** |
| ![Vinyl](gallery/studio.jpg) | ![Eclipse](gallery/eclipse.jpg) |

<details>
<summary>Show the other 10 themes</summary>

| Kelp | Cinder |
| :---: | :---: |
| ![Kelp](gallery/kelp.jpg) | ![Cinder](gallery/cinder.jpg) |
| **Pixel** | **Alpine** |
| ![Pixel](gallery/pixel.jpg) | ![Alpine](gallery/alpine.jpg) |
| **Glass** | **Midnight** |
| ![Glass](gallery/glass.jpg) | ![Midnight](gallery/black.jpg) |
| **Lagoon** | **Coral** |
| ![Lagoon](gallery/lagoon.jpg) | ![Coral](gallery/coral.jpg) |
| **Twilight** | **Frost** |
| ![Twilight](gallery/dusk.jpg) | ![Frost](gallery/frost.jpg) |

</details>

## DockDock Island

Track tasks from Codex, Antigravity and Claude Code. The spinner indicates activity and the percentage shows remaining quota when available. Click the task for details or the current track for playback controls.

When two agents are working, each side shows one task with its own color, quota and activity bar. Click either side for details.

![Codex and Antigravity running side by side](island-split.png)

| Task and music | Calendar and reminders |
| :---: | :---: |
| ![Running task and current track](island-live.png) | ![Monthly calendar and reminders](island-calendar.png) |

On displays without a notch, open the same tools from the menu bar.

## Using the Dock

- **Workspaces** — Pin apps, folders, files and links. Press Control–Option–W to switch layouts.
- **Live previews** — Hover over an app to see its open windows, switch between them or snap them to either side of the screen.
- **Music** — Skip tracks, pause or seek in Apple Music and Spotify.
- **Icons** — Choose the running indicator and its color. Limit magnification to the icon under the pointer.
- **Panel animations** — Pick an opening style for widgets and window previews.

| Joined | Liquid | Floating |
| :---: | :---: | :---: |
| ![Joined panel](open-joined.gif) | ![Liquid panel](open-liquid.gif) | ![Floating panel](open-floating.gif) |

## Build

DockDock is an open-source macOS app built with SwiftUI and AppKit. It leaves the system Dock settings unchanged. Building from source requires macOS 14 or later and Xcode 16 or later.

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
