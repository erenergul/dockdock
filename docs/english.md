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

Pick from 50 built-in widgets. Start a focus session, check the time in another city or see how much Codex quota remains.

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

Create a Status card under **Widgets → New widget** and copy its sample command. The app accepts a status, a short message and an optional percentage. The Status widget never runs code from the card.

```sh
dockdock="/Applications/DockDock.app/Contents/MacOS/DockDock"
"$dockdock" --widget list
id="REPLACE_WITH_WIDGET_UUID"
"$dockdock" --widget "$id" running "Tests" 65
"$dockdock" --widget "$id" success "Passed" 100
```

</details>

## Utilities

Read a local Git branch and changes, inspect local Docker containers, open localhost services or launch saved SSH destinations in Terminal. API Monitor checks HTTPS endpoints with HEAD while the card is open. Use OCR to copy text from a screen region, drop files onto AirDrop, and check AirPods battery levels. Choose **Island → System indicators** to show transfers, sound output, network rates and estimated device activity.

## Assistant

Press and release **⌥ Option twice** or choose **DockDock → Talk to Doki** in the menu bar. Allow microphone and speech recognition access when asked. Select your speech language in the Assistant panel. Wait for the red dot and **Listening**, then say “Start focus 25”. The Island shows the waveform and transcript. Pause to submit, press the red stop button to finish immediately, or click **×** to cancel. Simple commands run automatically. Multi-step plans and Mac commands triggered by “Hey Doki” require confirmation.

<p align="center">
  <img src="gallery/doki.png" width="536" alt="Doki in the Island with a live waveform and transcript in Turkish">
</p>

In **Settings → Doki**, you can disable double Option, enable spoken results or turn on **Wake with “Hey Doki”**. Both voice options are off by default. Wake mode keeps the microphone active in the background. The menu bar shows an orange microphone while waiting and a red waveform during commands. Closing the Island resumes waiting. Choose **Turn off Hey Doki** in the menu bar to stop. Doki pauses on screen lock, uses on-device speech recognition and does not save audio.

Use **Settings → Doki** to choose a voice, speed, model or personal command with up to five steps. Optional memory keeps three short exchanges in RAM for ten minutes. Say “Look at my screen” followed by a question to request a single window snapshot. Window capture and cloud requests require explicit approval. Use **Voice** and say “Yes, proceed” for eligible local plans.

Open **DockDock → Assistant…** from the menu bar or enable **Assistant shortcut** in Settings for **⌃⌥A**. Type “Start focus 25” or “Open Safari”. You can also dictate, review the transcript and submit. Mac commands work without a model.

<p align="center">
  <img src="gallery/assistant.png" width="500" alt="Reviewing a two-step plan in Assistant">
</p>

Try “Start focus 25 then Codex usage” in **Mac command**. Review up to five actions and choose **Approve and run**. On compatible Macs, **Plan with Apple** can propose steps using the local model. Cancelling or encountering an error stops the remaining steps. Completed actions stay in effect.

**Ask AI** supports Apple Intelligence on compatible Macs, a local Ollama or LM Studio server, or an API key for OpenAI, Anthropic or Gemini. **Screen guide** uses a single snapshot of the window you select. A suggested target can be highlighted. To press it, verify the accessible control and confirm its label. DockDock checks it again before pressing.

## Themes

Choose a theme and icon pack for each workspace. Thirteen of the 25 themes include animated scenes.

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
<summary>Kelp, Cinder and eight more themes</summary>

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

| Neon Rain | Deep Space |
| :---: | :---: |
| ![Neon Rain](gallery/neonRain.png) | ![Deep Space](gallery/deepSpace.png) |
| **Forest** | **Ocean** |
| ![Forest](gallery/forest.png) | ![Ocean](gallery/ocean.png) |

Try Lo-Fi Room, Pure Glass, Holographic, Retro Mac, Monochrome or Dynamic. **Theme workshop** lets you customize a gradient, corners, shadow and transparency. Export the look as JSON. Importing also applies the motion setting across workspaces.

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

Click the bar under the DD icon to minimize visible windows. Click again to restore the ones it moved. Drag pinned icons, running apps and widgets into one order in the Dock or under **DD → Reorder icons…**. Unpinned apps disappear when closed and return to their workspace position when reopened. The list also includes apps in **+N**.

If both Docks appear at the same edge, turn on **Settings → Hide the macOS Dock**. This optional setting enables auto-hide and delays the system Dock’s response to the pointer by at least an hour. Windows minimize into their macOS application icons. The Dock restarts briefly when the change takes effect. Turn the setting off or quit DockDock to restore your previous preferences. Press **⌥⌘D** to toggle the system Dock manually.

DockDock is an open-source macOS app built with SwiftUI and AppKit. Building from source requires macOS 14 or later and Xcode 16 or later.

```sh
git clone https://github.com/erenergul/dockdock.git
cd dockdock
Scripts/build.sh
open dist/DockDock.app
```

## Privacy

Window previews use Screen Recording. Accessibility enables individual window actions. Player controls may require Automation. Enable calendar and reminder access only if you use those integrations.

Dictation requires on-device speech recognition and microphone access. The camera mirror previews video while open. Optional daily usage tracking stores app names and estimated times locally. Turn it off to clear the counters. Public repository checks contact GitHub. Website and connection checks send HTTPS requests to the entered address. The web card runs your own HTML, CSS and JavaScript on demand.

Cloud models receive the prompt and any selected window snapshot when you explicitly share them. API calls may incur charges. Keys are stored in Keychain. The Apple model uses locally recognized window text. For local servers, check the selected model’s own data settings.

Active task titles can appear on screen. Before sharing your display, hide titles in Island settings and disable the corresponding Dock widgets. Clipboard history is off by default. If enabled, it keeps up to 20 items in memory. Notes and local tasks are stored as plain text. Weather sends the selected city and coordinates to Open-Meteo. Market charts send the selected symbol and period to Yahoo Finance.

[Report an issue](https://github.com/erenergul/dockdock/issues/new/choose) · [GPL-3.0-only](../LICENSE)
