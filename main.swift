// Do!! You!!! Radio — a tiny menu bar player for macOS.
// Build it with:  bash build.sh

import AppKit
import AVFoundation
import MediaPlayer

// MARK: - Station settings (change these to play a different station)

let stationName = "Do!! You!!! Radio"
let streamURL = URL(string: "https://doyouworld.out.airtime.pro/doyouworld_a")!
let websiteURL = URL(string: "https://doyou.world")!
// The station's schedule, used to show the current show in the menu. The stream itself doesn't carry show names.
let scheduleURL = URL(string: "https://doyouworld.airtime.pro/api/live-info-v2")!

// MARK: - Menu bar icon

/// A banana drawn in code: an outline when paused, filled in when playing.
/// It's a template image, so macOS colours it to match light or dark mode.
func bananaIcon(filled: Bool) -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
        // The shape is drawn on a 24×24 grid, then scaled down to 18×18.
        let scale = NSAffineTransform()
        scale.scale(by: 18.0 / 24.0)
        scale.concat()

        let banana = NSBezierPath()
        banana.move(to: NSPoint(x: 3, y: 13))
        banana.curve(to: NSPoint(x: 20, y: 8),
                     controlPoint1: NSPoint(x: 6, y: 20.5), controlPoint2: NSPoint(x: 16.5, y: 20))
        banana.line(to: NSPoint(x: 21, y: 5.5))   // stem
        banana.line(to: NSPoint(x: 19.5, y: 5))
        banana.line(to: NSPoint(x: 18.7, y: 8.2))
        banana.curve(to: NSPoint(x: 5, y: 10.5),
                     controlPoint1: NSPoint(x: 15.5, y: 12), controlPoint2: NSPoint(x: 9, y: 13.5))
        banana.close()

        NSColor.black.set()
        if filled {
            banana.fill()
        } else {
            banana.lineWidth = 1.6
            banana.lineJoinStyle = .round
            banana.stroke()
        }
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = stationName
    return image
}

// MARK: - The player

final class RadioController: NSObject {
    private let player = AVPlayer()
    private var statusObservation: NSKeyValueObservation?
    private var retryWork: DispatchWorkItem?
    private var scheduleTimer: Timer?

    private(set) var isPlaying = false
    private(set) var nowPlaying: String?
    private(set) var showStarts: Date?
    private(set) var showEnds: Date?
    var onChange: (() -> Void)?

    override init() {
        super.init()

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

        statusObservation = item.observe(\.status) { [weak self] item, _ in
            if item.status == .failed {
                DispatchQueue.main.async { self?.scheduleRetry() }
            }
        }

        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        changed()
        startScheduleUpdates()
    }

    func stop() {
        retryWork?.cancel()
        scheduleTimer?.invalidate()
        scheduleTimer = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        statusObservation = nil
        isPlaying = false
        nowPlaying = nil
        showStarts = nil
        showEnds = nil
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

    // The current show: ask the station's schedule which show is on when you press Play,
    // then again just after that show ends. Also check at least every 30 minutes,
    // in case the schedule changes partway through a show.
    private func startScheduleUpdates() {
        guard scheduleTimer == nil else { return }
        fetchCurrentShow()
    }

    private func checkSchedule(after seconds: TimeInterval) {
        scheduleTimer?.invalidate()
        let wait = min(max(seconds, 60), 30 * 60)
        scheduleTimer = Timer.scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in
            self?.fetchCurrentShow()
        }
    }

    private func fetchCurrentShow() {
        URLSession.shared.dataTask(with: scheduleURL) { [weak self] data, _, _ in
            var show: String?
            var starts: Date?
            var ends: Date?
            // If the schedule can't be reached, keep showing what we had and try again later.
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            // "current" is missing or empty between shows; then the menu says "Live".
            if let current = (json?["shows"] as? [String: Any])?["current"] as? [String: Any] {
                show = (current["name"] as? String).map(Self.cleanUp)
                let timezone = (json?["station"] as? [String: Any])?["timezone"] as? String
                starts = (current["starts"] as? String).flatMap { Self.parseTime($0, timezone: timezone) }
                ends = (current["ends"] as? String).flatMap { Self.parseTime($0, timezone: timezone) }
            }
            DispatchQueue.main.async {
                guard let self = self, self.isPlaying else { return }
                if show?.isEmpty ?? false { show = nil }
                if show == nil { starts = nil; ends = nil }
                if json != nil,
                   show != self.nowPlaying || starts != self.showStarts || ends != self.showEnds {
                    self.nowPlaying = show
                    self.showStarts = starts
                    self.showEnds = ends
                    self.changed()
                }
                // A few seconds' grace so the schedule has moved on to the next show.
                let untilEnd = ends.map { $0.timeIntervalSinceNow + 10 } ?? .infinity
                self.checkSchedule(after: untilEnd)
            }
        }.resume()
    }

    // The schedule gives times like "2026-12-03 14:00:00" in the station's own time zone.
    private static func parseTime(_ text: String, timezone: String?) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.timeZone = TimeZone(identifier: timezone ?? "Europe/London")
        return formatter.date(from: String(text.prefix(19)))
    }

    // Show names can arrive HTML-escaped, like "Bits &amp; Bobs".
    private static func cleanUp(_ name: String) -> String {
        var text = name
        for (code, char) in [("&amp;", "&"), ("&#039;", "'"), ("&quot;", "\""), ("&lt;", "<"), ("&gt;", ">")] {
            text = text.replacingOccurrences(of: code, with: char)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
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
        if let button = statusItem.button {
            button.image = bananaIcon(filled: radio.isPlaying)
            button.toolTip = radio.isPlaying ? "\(stationName): \(radio.nowPlaying ?? "Live")" : stationName
        }

        playItem.title = radio.isPlaying ? "Pause" : "Play"
        showItem.title = showTitle()
        showItem.isHidden = !radio.isPlaying
    }

    // The show's name and times, like "Soul Stew  12:00–14:00", in your own time zone
    // and 12- or 24-hour style. Just "Live" when the schedule lists no show.
    private func showTitle() -> String {
        guard let name = radio.nowPlaying else { return "Live" }
        guard let starts = radio.showStarts, let ends = radio.showEnds else { return name }
        let time = DateFormatter()
        time.setLocalizedDateFormatFromTemplate("jmm")
        return "\(name)  \(time.string(from: starts))–\(time.string(from: ends))"
    }

    @objc private func togglePlay() { radio.toggle() }

    @objc private func openWebsite() { NSWorkspace.shared.open(websiteURL) }
}

// MARK: - Start the app

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
app.run()
