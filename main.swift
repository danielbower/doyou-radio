// Do!! You!!! Radio — a tiny menu bar player for macOS.
// Build it with:  bash build.sh

import AppKit
import AVFoundation
import MediaPlayer

// MARK: - Station settings (change these to play a different station)

let stationName = "Do!! You!!! Radio"
let streamURL = URL(string: "https://doyouworld.out.airtime.pro/doyouworld_a")!
let websiteURL = URL(string: "https://doyou.world")!

// MARK: - The player

final class RadioController: NSObject, AVPlayerItemMetadataOutputPushDelegate {
    private let player = AVPlayer()
    private var statusObservation: NSKeyValueObservation?
    private var retryWork: DispatchWorkItem?

    private(set) var isPlaying = false
    private(set) var nowPlaying: String?
    var onChange: (() -> Void)?

    var volume: Float {
        get { player.volume }
        set {
            player.volume = newValue
            UserDefaults.standard.set(newValue, forKey: "volume")
        }
    }

    override init() {
        super.init()
        player.volume = (UserDefaults.standard.object(forKey: "volume") as? Float) ?? 0.8

        // If the stream drops or the server hangs up, try to reconnect.
        let names: [Notification.Name] = [
            AVPlayerItem.failedToPlayToEndTimeNotification,
            AVPlayerItem.playbackStalledNotification,
            AVPlayerItem.didPlayToEndTimeNotification,
        ]
        for name in names {
            NotificationCenter.default.addObserver(
                self, selector: #selector(streamDropped(_:)), name: name, object: nil)
        }
    }

    // Live radio: "play" always joins the stream fresh, so you hear what's on now
    // rather than resuming from where you paused.
    func play() {
        retryWork?.cancel()

        let item = AVPlayerItem(url: streamURL)
        let metadata = AVPlayerItemMetadataOutput(identifiers: nil)
        metadata.setDelegate(self, queue: .main)
        item.add(metadata)

        statusObservation = item.observe(\.status) { [weak self] item, _ in
            if item.status == .failed {
                DispatchQueue.main.async { self?.scheduleRetry() }
            }
        }

        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        changed()
    }

    func stop() {
        retryWork?.cancel()
        player.pause()
        player.replaceCurrentItem(with: nil)
        statusObservation = nil
        isPlaying = false
        nowPlaying = nil
        changed()
    }

    func toggle() {
        if isPlaying { stop() } else { play() }
    }

    @objc private func streamDropped(_ note: Notification) {
        DispatchQueue.main.async {
            guard let item = note.object as? AVPlayerItem, item == self.player.currentItem else { return }
            self.scheduleRetry()
        }
    }

    private func scheduleRetry() {
        guard isPlaying else { return }
        retryWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.isPlaying, self.player.timeControlStatus != .playing else { return }
            self.play()
        }
        retryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    // The stream sends the current show name as metadata; show it in the menu.
    func metadataOutput(_ output: AVPlayerItemMetadataOutput,
                        didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup],
                        from track: AVPlayerItemTrack?) {
        for group in groups {
            for entry in group.items {
                if let title = entry.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !title.isEmpty {
                    nowPlaying = title
                    changed()
                    return
                }
            }
        }
    }

    // Keyboard play/pause key and Control Centre's Now Playing.
    func setUpMediaKeys() {
        let center = MPRemoteCommandCenter.shared()
        _ = center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.toggle(); return .success
        }
        _ = center.playCommand.addTarget { [weak self] _ in
            if self?.isPlaying == false { self?.play() }
            return .success
        }
        _ = center.pauseCommand.addTarget { [weak self] _ in
            self?.stop(); return .success
        }
        _ = center.stopCommand.addTarget { [weak self] _ in
            self?.stop(); return .success
        }
    }

    private func changed() {
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: nowPlaying ?? stationName,
            MPMediaItemPropertyArtist: stationName,
            MPNowPlayingInfoPropertyIsLiveStream: true,
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .stopped
        onChange?()
    }
}

// MARK: - The menu bar icon and menu

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let radio = RadioController()
    private var statusItem: NSStatusItem!
    private let showItem = NSMenuItem()
    private let playItem = NSMenuItem()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let menu = NSMenu()

        let titleItem = NSMenuItem(title: stationName, action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        showItem.isEnabled = false
        menu.addItem(showItem)
        menu.addItem(.separator())

        playItem.target = self
        playItem.action = #selector(togglePlay)
        menu.addItem(playItem)
        menu.addItem(.separator())

        let volumeLabel = NSMenuItem(title: "Volume", action: nil, keyEquivalent: "")
        volumeLabel.isEnabled = false
        menu.addItem(volumeLabel)

        let slider = NSSlider(value: Double(radio.volume), minValue: 0, maxValue: 1,
                              target: self, action: #selector(volumeChanged(_:)))
        slider.isContinuous = true
        slider.frame = NSRect(x: 20, y: 4, width: 180, height: 22)
        let sliderView = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 30))
        sliderView.addSubview(slider)
        let volumeItem = NSMenuItem()
        volumeItem.view = sliderView
        menu.addItem(volumeItem)
        menu.addItem(.separator())

        let siteItem = NSMenuItem(title: "Open doyou.world", action: #selector(openWebsite), keyEquivalent: "")
        siteItem.target = self
        menu.addItem(siteItem)

        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu

        radio.onChange = { [weak self] in self?.refresh() }
        radio.setUpMediaKeys()
        refresh()
    }

    private func refresh() {
        let symbol = radio.isPlaying ? "radio.fill" : "radio"
        if let button = statusItem.button {
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: stationName) {
                image.isTemplate = true
                button.image = image
                button.title = ""
            } else {
                button.image = nil
                button.title = "DY"
            }
            button.toolTip = radio.isPlaying ? "\(stationName): \(radio.nowPlaying ?? "Live")" : stationName
        }

        playItem.title = radio.isPlaying ? "Pause" : "Play"
        showItem.title = "On now: \(radio.nowPlaying ?? "Live")"
        showItem.isHidden = !radio.isPlaying
    }

    @objc private func togglePlay() { radio.toggle() }

    @objc private func volumeChanged(_ sender: NSSlider) {
        radio.volume = Float(sender.doubleValue)
    }

    @objc private func openWebsite() { NSWorkspace.shared.open(websiteURL) }
}

// MARK: - Start the app

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
app.run()
