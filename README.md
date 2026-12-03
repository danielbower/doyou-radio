# DoYou Radio

A tiny menu bar app for macOS that plays [Do!! You!!! Radio](https://doyou.world), the independent station broadcasting live from London.

Click the banana in your menu bar, press Play, and see which show is on.

> **Unofficial.** This is a fan-made app. It isn't made by, affiliated with or endorsed by Do!! You!!! Radio. It plays the station's public stream; please support the station at [doyou.world](https://doyou.world).

<!-- TODO: add a screenshot of the open menu, e.g. docs/screenshot.png -->

## What it does

- Plays the live stream from your menu bar. There's no window and no Dock icon.
- Shows the show that's on now and its times, like **Soul Stew  12:00–14:00**, taken from the station's schedule.
- Works with your keyboard's play/pause key and with Now Playing in Control Centre.
- Reconnects by itself if the stream drops.
- Uses your Mac's own volume controls.

## Requirements

- macOS 12 Monterey or later
- To build it yourself: Apple's Command Line Tools (free, no Apple account needed)

## Install

### Download

Works on Apple Silicon and Intel Macs.

1. Download the `.zip` from the [latest release](../../releases/latest) and unzip it.
2. Move **DoYou Radio** into your Applications folder.
3. Open it. The first time, macOS will warn that it can't check the app for malicious software, because the app isn't notarized by Apple. To open it anyway:
   - **macOS 15 Sequoia or later:** click **Done**, go to **System Settings → Privacy & Security**, scroll down, click **Open Anyway**, and confirm.
   - **macOS 12 to 14:** Control-click the app, choose **Open**, then click **Open** again.

   You only need to do this once.

### Build it yourself

1. If you haven't already, install the Command Line Tools in Terminal:

   ```bash
   xcode-select --install
   ```

2. Download this repository (green **Code** button → **Download ZIP**, or `git clone`), then in Terminal:

   ```bash
   cd path/to/doyou-radio
   bash build.sh
   ```

This builds `DoYou Radio.app`, copies it to `~/Applications` and opens it. Look for the banana in your menu bar.

To make a release zip instead, run `bash build.sh --release`. It goes in `dist/`, and nothing is installed.

## Using it

- Click the banana for Play/Pause and the show that's on now.
- The banana is an outline when paused and filled in when playing.
- Change the volume with your Mac's volume keys or Control Centre.
- To start it when you log in: **System Settings → General → Login Items** → add **DoYou Radio**.

## How it works

It's a single Swift file, [`main.swift`](main.swift), using AppKit and AVFoundation, with no third-party code.

- **Audio:** the station's public Icecast stream.
- **Show names and times:** the stream doesn't include show names, so the app reads the station's public Airtime schedule. It checks when you press Play, just after each show ends, and at least every 30 minutes, and only while it's playing.
- **Icons:** the menu bar banana and the app icon are both drawn in code ([`makeicon.swift`](makeicon.swift) makes the app icon at build time), so there are no image files.

The app collects no data and makes no network requests other than the stream and the schedule.

## Another station

Stations on Airtime can work too. Change `stationName`, `streamURL`, `websiteURL` and `scheduleURL` at the top of `main.swift`, then run `bash build.sh` again.

## Licence

MIT. See [LICENSE](LICENSE). The licence covers this app's code only, not the station's name, stream or shows.
