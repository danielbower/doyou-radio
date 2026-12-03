# DoYou Radio

A menu bar app for macOS that plays Do!! You!!! Radio.

## Build and install

In Terminal:

    cd path/to/doyou-radio
    bash build.sh

This builds `DoYou Radio.app`, copies it to `~/Applications` and opens it. A radio icon appears in the menu bar.

If it says Swift isn't installed, run `xcode-select --install`, accept the prompt, and run `bash build.sh` again.

## Using it

- Click the radio icon for Play/Pause and the show that's on now. Use your Mac's volume keys or Control Centre to change the volume.
- The play/pause key on your keyboard works too, and it shows up in Control Centre's Now Playing.
- If the stream drops, it reconnects by itself after a few seconds.
- To start it when you log in: System Settings → General → Login Items → add `DoYou Radio`.

## Another station

Change `stationName`, `streamURL` and `websiteURL` at the top of `main.swift`, then run `bash build.sh` again.
