import Combine
import AppKit
import SwiftUI

// Now Playing — a macOS rebuild of the Omarchy plugin io.github.sumdahl.media (MIT, sumdahl).
// MPRIS has no macOS equivalent available without extra tools, so the players are read over
// AppleScript: Music.app and Spotify (only when already running — never launches them).

struct MediaPlayer: Equatable {
  var app = ""            // "Music" | "Spotify"
  var title = "", artist = "", album = "", albumArtist = ""
  var track = 0, disc = 0
  var length: Double = 0, position: Double = 0
  var playing = false, shuffle = false
  var loop = 0            // 0 off, 1 playlist, 2 track
  var artURL = ""         // Spotify http(s) art, or a local file for Music
  var isSpotify: Bool { app == "Spotify" }
  var hasMedia: Bool { !title.isEmpty || !artist.isEmpty }
}

final class MediaModel: ObservableObject {
  static let shared = MediaModel()
  @Published var players: [MediaPlayer] = []
  @Published var picked: String?
  @Published var art: NSImage?
  private var artKey = ""
  private let q = DispatchQueue(label: "media")
  private var timer: Timer?
  private var tick: Timer?
  private let artFile = NSTemporaryDirectory() + "barpanel-music-art"

  var active: MediaPlayer? {
    if let p = picked, let m = players.first(where: { $0.app == p }) { return m }
    return players.first { $0.playing } ?? players.first
  }

  func start() {
    poll()
    timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.poll() }
    // local position interpolation between polls, so the seek bar moves smoothly
    tick = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      guard let self else { return }
      for i in players.indices where players[i].playing { players[i].position = min(players[i].length, players[i].position + 1) }
    }
  }

  private func running(_ id: String) -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty }

  // `media-control` (brew) reads macOS's system-wide Now Playing — browsers, Podcasts, any app.
  // Used when installed; otherwise Music/Spotify are read over AppleScript.
  static let mc = ["/opt/homebrew/bin/media-control", "/usr/local/bin/media-control"].first { FileManager.default.isExecutableFile(atPath: $0) }
  private var mcArtKey = ""

  private func readSystem() -> MediaPlayer? {
    guard let mc = Self.mc else { return nil }
    var out = run(mc, ["get", "--no-artwork"])
    if !out.contains("{") { out = run(mc, ["get"]) }
    guard let j = try? JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any] else { return nil }
    let bid = j["bundleIdentifier"] as? String ?? ""
    let name = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? "Now Playing"
    var p = MediaPlayer(app: bid == "com.spotify.client" ? "Spotify" : bid == "com.apple.Music" ? "Music" : name,
                        title: j["title"] as? String ?? "", artist: j["artist"] as? String ?? "", album: j["album"] as? String ?? "")
    p.length = (j["duration"] as? NSNumber)?.doubleValue ?? 0
    var pos = (j["elapsedTime"] as? NSNumber)?.doubleValue ?? 0
    p.playing = (j["playing"] as? Bool) ?? false
    if p.playing, let ts = j["timestamp"] as? String, let d = ISO8601DateFormatter.frac.date(from: ts) ?? ISO8601DateFormatter().date(from: ts) {
      pos += Date().timeIntervalSince(d) * ((j["playbackRate"] as? NSNumber)?.doubleValue ?? 1)
    }
    p.position = min(p.length > 0 ? p.length : pos, pos).rounded()
    p.track = (j["trackNumber"] as? NSNumber)?.intValue ?? 0
    p.artURL = "mc:" + p.title + "|" + p.artist
    return p.hasMedia ? p : nil
  }

  func poll() {
    if Self.mc != nil {
      q.async { [weak self] in
        guard let self else { return }
        let p = self.readSystem()
        DispatchQueue.main.async {
          let out = p.map { [$0] } ?? []
          let changed = out != self.players
          self.players = out
          if changed { self.push(); self.loadArt() }
        }
      }
      return
    }
    let music = running("com.apple.Music"), spotify = running("com.spotify.client")
    guard music || spotify else {
      if !players.isEmpty { players = []; push() }
      return
    }
    q.async { [weak self] in
      guard let self else { return }
      var out: [MediaPlayer] = []
      if spotify, let p = self.read("Spotify") { out.append(p) }
      if music, let p = self.read("Music") { out.append(p) }
      DispatchQueue.main.async {
        let changed = out != self.players
        self.players = out
        if changed { self.push(); self.loadArt() }
      }
    }
  }

  private func read(_ app: String) -> MediaPlayer? {
    let sep = "\u{1F}"
    let src: String
    if app == "Spotify" {
      src = """
      tell application "Spotify"
        if player state is stopped then return ""
        set t to current track
        set r to "off"
        if repeating then set r to "all"
        return (name of t) & "\(sep)" & (artist of t) & "\(sep)" & (album of t) & "\(sep)" & (album artist of t) & "\(sep)" & (track number of t) & "\(sep)" & (disc number of t) & "\(sep)" & ((duration of t) / 1000) & "\(sep)" & player position & "\(sep)" & (player state as text) & "\(sep)" & shuffling & "\(sep)" & r & "\(sep)" & (artwork url of t)
      end tell
      """
    } else {
      src = """
      tell application "Music"
        if player state is stopped then return ""
        set t to current track
        return (name of t) & "\(sep)" & (artist of t) & "\(sep)" & (album of t) & "\(sep)" & (album artist of t) & "\(sep)" & (track number of t) & "\(sep)" & (disc number of t) & "\(sep)" & (duration of t) & "\(sep)" & player position & "\(sep)" & (player state as text) & "\(sep)" & shuffle enabled & "\(sep)" & (song repeat as text) & "\(sep)" & (persistent ID of t)
      end tell
      """
    }
    let r = run("/usr/bin/osascript", ["-e", src]).trimmingCharacters(in: .newlines)
    let f = r.components(separatedBy: sep)
    guard f.count >= 12 else { return nil }
    func d(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    var p = MediaPlayer(app: app, title: f[0], artist: f[1], album: f[2], albumArtist: f[3],
                        track: Int(f[4]) ?? 0, disc: Int(f[5]) ?? 0, length: d(f[6]), position: d(f[7]),
                        playing: f[8] == "playing", shuffle: f[9] == "true")
    p.loop = ["all": 1, "one": 2].first { f[10] == $0.key }?.value ?? 0
    p.artURL = app == "Spotify" ? f[11] : "music:" + f[11]
    // position is not part of equality-sensitive state for redraw churn: round it
    p.position = p.position.rounded()
    return p
  }

  private func loadArt() {
    guard let a = active, a.artURL != artKey else { return }
    artKey = a.artURL
    let key = a.artURL
    q.async { [weak self] in
      guard let self else { return }
      var img: NSImage?
      if key.hasPrefix("mc:"), let mc = Self.mc,
         let j = try? JSONSerialization.jsonObject(with: Data(run(mc, ["get"]).utf8)) as? [String: Any],
         let b64 = j["artworkData"] as? String, let d = Data(base64Encoded: b64) { img = NSImage(data: d) }
      else if key.hasPrefix("http"), let u = URL(string: key), let d = try? Data(contentsOf: u) { img = NSImage(data: d) }
      else if key.hasPrefix("music:") {
        try? FileManager.default.removeItem(atPath: self.artFile)
        _ = run("/usr/bin/osascript", ["-e", """
          tell application "Music"
            if (count of artworks of current track) is 0 then return ""
            set d to raw data of artwork 1 of current track
          end tell
          set fh to open for access (POSIX file "\(self.artFile)") with write permission
          set eof fh to 0
          write d to fh
          close access fh
          """])
        img = NSImage(contentsOfFile: self.artFile)
      }
      DispatchQueue.main.async { if self.artKey == key { self.art = img } }
    }
  }

  // MARK: actions

  private func tell(_ app: String, _ body: String) {
    q.async { [weak self] in
      _ = run("/usr/bin/osascript", ["-e", "tell application \"\(app)\" to \(body)"])
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self?.poll() }
    }
  }
  private func mcRun(_ args: [String]) {
    guard let mc = Self.mc else { return }
    q.async { [weak self] in
      _ = run(mc, args)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.poll() }
    }
  }
  func action(_ a: String) {
    guard let p = active else { return }
    let generic = Self.mc != nil && !(p.isSpotify || p.app == "Music")
    if Self.mc != nil, ["playpause", "next", "previous"].contains(a) {
      mcRun([["playpause": "toggle-play-pause", "next": "next-track", "previous": "previous-track"][a]!]); return
    }
    if generic && a == "raise" { return }
    switch a {
    case "playpause": tell(p.app, "playpause")
    case "next": tell(p.app, "next track")
    case "previous": tell(p.app, "previous track")
    case "shuffle": tell(p.app, p.isSpotify ? "set shuffling to not shuffling" : "set shuffle enabled to not shuffle enabled")
    case "repeat":
      if p.isSpotify { tell(p.app, "set repeating to not repeating") }
      else { tell(p.app, "set song repeat to \(["all", "one", "off"][p.loop])") }   // off→all→one→off
    case "raise": NSWorkspace.shared.open(URL(fileURLWithPath: p.isSpotify ? "/Applications/Spotify.app" : "/System/Applications/Music.app"))
    default: break
    }
  }
  func seek(_ t: Double) {
    guard let p = active else { return }
    if let i = players.firstIndex(where: { $0.app == p.app }) { players[i].position = t }
    if Self.mc != nil { mcRun(["seek", String(Int(t))]); return }
    tell(p.app, "set player position to \(Int(t))")
  }

  // MARK: bar item

  func push() {
    guard let p = active, p.hasMedia else { bar(["--set", "media", "drawing=off"]); return }
    let alpha = p.playing ? "ff" : "8c"
    bar(["--set", "media", "drawing=on", "icon=\(G(p.playing ? 0xF0388 : 0xF03E4))",
         "icon.color=\(Palette.shared.argb("foreground", 0xCBE0F0, alpha: alpha))"])
  }
}

func fmtTime(_ s: Double) -> String {
  let t = Int(max(0, s)), h = t / 3600, m = (t % 3600) / 60, sec = t % 60
  return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
}

struct MediaPanel: View {
  @ObservedObject var m: MediaModel
  @Local private var dragPos: Double? = nil

  var accent: Color { m.active?.isSpotify == true ? Color(hex: 0x1DB954) : T.accent }

  var body: some View {
    PanelCard(width: 340) {
      if let p = m.active {
        VStack(alignment: .leading, spacing: px(12)) {
          hero(p)
          if p.length > 0 { progress(p) }
          transport(p)
          if m.players.count > 1 { sources(p) }
        }
      } else {
        Text("Nothing playing").font(T.font(11)).foregroundStyle(T.darker(1.5))
      }
    }
  }

  func hero(_ p: MediaPlayer) -> some View {
    HStack(alignment: .center, spacing: px(12)) {
      ZStack {
        Rectangle().fill(T.fg.opacity(0.04))
        if let a = m.art {
          Image(nsImage: a).resizable().aspectRatio(contentMode: .fill)
            .frame(width: px(92), height: px(92)).clipped()
        } else {
          Glyph(0xF075A, size: 28, color: T.darker(1.4))
        }
      }
      .frame(width: px(96), height: px(96))
      .overlay(Rectangle().strokeBorder(T.fg.opacity(0.4), lineWidth: 1))
      .contentShape(Rectangle())
      .onTapGesture { m.action("raise"); PanelController.shared.close() }
      .onHover { h in if h { NSCursor.pointingHand.push() } else { NSCursor.pop() } }

      VStack(alignment: .leading, spacing: px(3)) {
        Text(p.title.isEmpty ? p.app : p.title).font(T.font(13, .bold)).foregroundStyle(T.fg).lineLimit(2)
        if !p.artist.isEmpty { Text(p.artist).font(T.font(11)).foregroundStyle(T.darker(1.3)).lineLimit(1) }
        if !p.album.isEmpty { Text(p.album).font(T.font(10)).foregroundStyle(T.darker(1.6)).lineLimit(1) }
        let sec = secondary(p)
        if !sec.isEmpty { Text(sec).font(T.font(10)).foregroundStyle(T.darker(1.8)).lineLimit(1) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  func secondary(_ p: MediaPlayer) -> String {
    var parts: [String] = []
    if !p.albumArtist.isEmpty && p.albumArtist != p.artist { parts.append(p.albumArtist) }
    if p.track > 0 { parts.append(p.disc > 1 ? "Disc \(p.disc) · Track \(p.track)" : "Track \(p.track)") }
    return parts.joined(separator: " · ")
  }

  func progress(_ p: MediaPlayer) -> some View {
    let pos = dragPos ?? p.position
    return VStack(spacing: px(2)) {
      GeometryReader { geo in
        let knob = px(14), w = max(1, geo.size.width - knob)
        let f = min(1, max(0, pos / max(1, p.length)))
        ZStack(alignment: .leading) {
          Capsule().fill(T.fg.opacity(0.18)).frame(height: px(4)).padding(.horizontal, knob / 2)
          Capsule().fill(accent).frame(width: max(0, w * f), height: px(4)).padding(.leading, knob / 2)
            .animation(.timingCurve(0.33, 1, 0.68, 1, duration: 0.14), value: f)
          Circle().fill(T.fg).overlay(Circle().strokeBorder(T.bg, lineWidth: px(2)))
            .frame(width: knob, height: knob).offset(x: w * f)
            .animation(.timingCurve(0.33, 1, 0.68, 1, duration: 0.14), value: f)
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
          .onChanged { g in dragPos = Double(max(0, min(1, (g.location.x - knob / 2) / w))) * p.length }
          .onEnded { _ in if let v = dragPos { m.seek(v) }; dragPos = nil })
      }
      .frame(height: px(22))
      HStack {
        Text(fmtTime(pos)); Spacer(); Text(fmtTime(p.length))
      }
      .font(T.font(10)).foregroundStyle(T.darker(1.5))
    }
  }

  func transport(_ p: MediaPlayer) -> some View {
    HStack(spacing: px(4)) {
      if p.isSpotify || p.app == "Music" {
      MediaButton(icon: 0xF049D, selected: p.shuffle, help: p.shuffle ? "Shuffle on" : "Shuffle off") { m.action("shuffle") }
      }
      MediaButton(icon: 0xF04AE, help: "Previous") { m.action("previous") }
      MediaButton(icon: p.playing ? 0xF03E4 : 0xF040A, size: 18, padX: 14, help: p.playing ? "Pause" : "Play") { m.action("playpause") }
      MediaButton(icon: 0xF04AD, help: "Next") { m.action("next") }
      if p.isSpotify || p.app == "Music" {
      MediaButton(icon: p.loop == 2 ? 0xF0458 : 0xF0456, selected: p.loop != 0,
                  help: ["Repeat off", "Repeat playlist", "Repeat track"][p.loop]) { m.action("repeat") }
      }
    }
    .frame(maxWidth: .infinity)
  }

  func sources(_ cur: MediaPlayer) -> some View {
    VStack(alignment: .leading, spacing: px(6)) {
      OSeparator()
      OSection("SOURCES")
      VStack(spacing: px(2)) {
        ForEach(m.players, id: \.app) { s in
          ORow(current: s.app == cur.app, action: { m.picked = s.app; m.push() }) {
            Glyph(s.playing ? 0xF03E4 : 0xF040A, size: 12).frame(width: px(18))
            VStack(alignment: .leading, spacing: 0) {
              Text(s.title).font(T.font(11, s.app == cur.app ? .bold : .regular)).foregroundStyle(T.fg).lineLimit(1)
              Text(s.app).font(T.font(10)).foregroundStyle(T.darker(1.5))
            }
            .padding(.leading, px(8))
          }
        }
      }
    }
  }
}

/// Omarchy Button: no fill at rest, hover α0.08, pressed α0.22, selected α0.18.
struct MediaButton: View {
  let icon: UInt32
  var size: CGFloat = 14
  var selected = false
  var padX: CGFloat = 10
  var help = ""
  let action: () -> Void
  @Local private var hover = false
  var body: some View {
    Glyph(icon, size: size)
      .padding(.horizontal, px(padX)).padding(.vertical, px(6))
      .background(Rectangle().fill(T.fg.opacity(selected ? 0.18 : (hover ? 0.08 : 0))))
      .contentShape(Rectangle())
      .onHover { hover = $0 }
      .onTapGesture(perform: action)
      .help(help)
  }
}

extension ISO8601DateFormatter {
  static let frac: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
}
