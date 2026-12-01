import SwiftUI
import AppKit
import Combine
import CoreWLAN
import CoreAudio
import IOBluetooth

// Panels re-created from Omarchy's shell/plugins/panels/*/Panel.qml (quattro).

// MARK: - Clock / calendar

final class CalendarModel: ObservableObject {
  @Published var month: Date = Calendar.current.startOfMonth(Date())
  /// 1 = Sunday, 2 = Monday. Defaults to the locale's first weekday, like Omarchy.
  @Published var firstWeekday: Int = UserDefaults.standard.object(forKey: "firstWeekday") as? Int ?? Calendar.current.firstWeekday
  func step(_ d: Int) { month = Calendar.current.date(byAdding: .month, value: d, to: month)! }
  func stepYear(_ d: Int) { month = Calendar.current.date(byAdding: .year, value: d, to: month)! }
  func today() { month = Calendar.current.startOfMonth(Date()) }
  func toggleWeekStart() {
    firstWeekday = firstWeekday == 2 ? 1 : 2
    UserDefaults.standard.set(firstWeekday, forKey: "firstWeekday")
  }
}

extension Calendar {
  func startOfMonth(_ d: Date) -> Date { date(from: dateComponents([.year, .month], from: d))! }
}

private let monthDay: DateFormatter = { let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("MMMMd"); f.dateFormat = "MMMM d"; return f }()

/// The calendar is drawn at 80% of Omarchy's size (it felt too big at full size).
let calScale: CGFloat = 0.8
func cpx(_ v: CGFloat) -> CGFloat { px(v) * calScale }
func cfont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { T.font(size * calScale, weight) }

struct ClockPanel: View {
  @ObservedObject var m: CalendarModel
  @Local private var now = Date()
  @Local private var heroHover = false
  private let tick = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

  // Grid geometry: week column 32, gutter 14, 7 cells of 52, spacing 2 → 426 wide.
  private var weekW: CGFloat { cpx(32) }
  private var gutter: CGFloat { cpx(14) }
  private var cellW: CGFloat { cpx(52) }
  private var cellH: CGFloat { cpx(34) }
  private var gap: CGFloat { cpx(2) }
  private var gridW: CGFloat { weekW + gap + gutter + gap + cellW * 7 + gap * 6 }

  var body: some View {
    let isCurrent = Calendar.current.isDate(m.month, equalTo: now, toGranularity: .month)
    PanelCard(width: 560 * calScale, spacing: 8 * calScale) {
      VStack(spacing: 0) {
        hero(isCurrent: isCurrent)
        yearRail.padding(.top, cpx(8) + cpx(6))
        grid.padding(.top, cpx(8) + cpx(18))
        footer.padding(.top, cpx(8))
      }
      .frame(maxWidth: .infinity)
    }
    .onReceive(tick) { now = $0 }
  }

  func hero(isCurrent: Bool) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: cpx(22)) {
      GlyphShape(cp: 0xF00ED).fill(T.fg).frame(width: cpx(42), height: cpx(42))
        .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - cpx(4) }
      Text(monthDay.string(from: now)).font(.custom(T.fontName, size: cpx(52)).weight(.bold)).fixedSize()
    }
    .foregroundStyle(T.fg)
    .frame(maxWidth: .infinity)
    .contentShape(Rectangle())
    .onTapGesture { if !isCurrent { withAnimation(.easeOut(duration: 0.15)) { m.today() } } }
    .help(isCurrent ? "" : "Back to today")
  }

  var yearRail: some View {
    let cal = Calendar.current
    let y = cal.component(.year, from: now)
    let day = cal.ordinality(of: .day, in: .year, for: now) ?? 1
    let days = cal.range(of: .day, in: .year, for: now)?.count ?? 365
    let f = Double(day - 1) / Double(days)
    return HStack(spacing: cpx(12)) {
      Text(String(y)).font(cfont(11)).tracking(1).foregroundStyle(T.darker(1.5))
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Rectangle().fill(T.fg.opacity(0.12))
          Rectangle().fill(T.fg).frame(width: g.size.width * f)
        }
        .frame(height: cpx(6))
        .frame(maxHeight: .infinity)
      }
      .frame(height: cpx(12))
      Text("\(Int((f * 100).rounded()))%").font(cfont(11)).foregroundStyle(T.fg)
    }
    .frame(width: gridW)
  }

  func isoWeek(_ d: Date) -> Int {
    var c = Calendar(identifier: .iso8601); c.timeZone = .current
    // ISO week of the row's Thursday
    let thursday = c.date(byAdding: .day, value: (5 - c.component(.weekday, from: d) + 7) % 7, to: d) ?? d
    return c.component(.weekOfYear, from: thursday)
  }

  var grid: some View {
    var cal = Calendar.current
    cal.firstWeekday = m.firstWeekday
    let first = m.month
    let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
    let start = cal.date(byAdding: .day, value: -lead, to: first)!
    let days = (0 ..< 42).map { cal.date(byAdding: .day, value: $0, to: start)! }
    let names = cal.shortStandaloneWeekdaySymbols.map { $0.uppercased() }
    let ordered = Array(names[(cal.firstWeekday - 1)...] + names[..<(cal.firstWeekday - 1)])
    return VStack(spacing: cpx(3)) {
      HStack(spacing: gap) {
        WeekToggle(width: weekW, height: cpx(16)) { m.toggleWeekStart() }
          .help(m.firstWeekday == 2 ? "Start weeks on Sunday" : "Start weeks on Monday")
        Color.clear.frame(width: gutter, height: cpx(16))
        ForEach(0 ..< 7, id: \.self) { i in
          Text(ordered[i]).font(cfont(10, .bold)).tracking(1).foregroundStyle(T.darker(1.5))
            .frame(width: cellW, height: cpx(16))
        }
      }
      ForEach(0 ..< 6, id: \.self) { r in
        HStack(spacing: gap) {
          Text("\(isoWeek(days[r * 7]))").font(cfont(10)).foregroundStyle(T.darker(1.9))
            .frame(width: weekW, height: cellH)
          Color.clear.frame(width: gutter, height: cellH)
          ForEach(0 ..< 7, id: \.self) { c in
            let d = days[r * 7 + c]
            let inMonth = cal.isDate(d, equalTo: first, toGranularity: .month)
            let today = cal.isDateInToday(d)
            let wd = cal.component(.weekday, from: d)
            let color: Color = !inMonth ? T.darker(2.2) : (wd == 1 || wd == 7 ? T.darker(1.45) : T.fg)
            Text("\(cal.component(.day, from: d))")
              .font(cfont(12, today ? .bold : .regular)).foregroundStyle(color)
              .frame(width: cellW, height: cellH)
              .overlay(Rectangle().strokeBorder(T.fg.opacity(today ? 0.4 : 0), lineWidth: 1))
          }
        }
      }
    }
    .overlay(alignment: .topLeading) {
      Rectangle().fill(T.fg.opacity(0.1)).frame(width: 1, height: cellH * 6 + cpx(3) * 5)
        .offset(x: weekW + gap + (gutter / 2).rounded(), y: cpx(16) + cpx(3))
    }
    .frame(width: gridW)
  }

  var footer: some View {
    HStack(spacing: 0) {
      OIconButton(icon: 0xF0141, size: 14 * calScale, help: "Previous month") { withAnimation(.easeOut(duration: 0.12)) { m.step(-1) } }
        .offset(x: -cpx(8))
      Spacer()
      Text(m.month.formatted(.dateTime.month(.wide).year()).uppercased())
        .font(cfont(12)).tracking(1).foregroundStyle(T.dim).lineLimit(1)
        .frame(width: cpx(130) + cpx(40))
      Spacer()
      OIconButton(icon: 0xF0142, size: 14 * calScale, help: "Next month") { withAnimation(.easeOut(duration: 0.12)) { m.step(1) } }
        .offset(x: cpx(8))
    }
    .frame(width: gridW)
  }
}

struct WeekToggle: View {
  let width: CGFloat; let height: CGFloat; let action: () -> Void
  @Local private var hover = false
  var body: some View {
    Text("W").font(cfont(10, .bold)).tracking(1).foregroundStyle(hover ? T.fg : T.darker(1.9))
      .frame(width: width, height: height)
      .background(Rectangle().fill(T.fg.opacity(hover ? 0.08 : 0)))
      .contentShape(Rectangle()).onHover { hover = $0 }.onTapGesture(perform: action)
  }
}

// MARK: - Audio

func audioMood(_ v: Double, muted: Bool) -> String {
  if muted { return "Muted" }
  switch v {
  case ...0.001: return "Silenced"
  case ..<0.15: return "Whisper"
  case ..<0.30: return "Murmur"
  case ..<0.50: return "Easy listening"
  case ..<0.70: return "Steady groove"
  case ..<0.85: return "Cranked up"
  case ..<0.999: return "Party mode"
  default: return "Concert hall"
  }
}

struct AudioPanel: View {
  @Local private var vol = Audio.volume(input: false)
  @Local private var micVol = Audio.volume(input: true)
  @Local private var muted = Audio.muted
  @Local private var outs = Audio.devices(input: false)
  @Local private var ins = Audio.devices(input: true)
  @Local private var outID = Audio.defaultDevice(input: false)
  @Local private var inID = Audio.defaultDevice(input: true)

  func isHeadphones(_ d: AudioDevice?) -> Bool {
    guard let d else { return false }
    let n = d.name.lowercased()
    return ["headphone", "airpods", "buds", "beats", "headset"].contains(where: n.contains) || d.transport == kAudioDeviceTransportTypeBluetooth
  }
  var heroGlyph: UInt32 {
    if isHeadphones(outs.first { $0.id == outID }) { return 0xF02CB }
    if muted || vol <= 0.001 { return 0xEEE8 }
    return vol >= 0.67 ? 0xF028 : (vol >= 0.34 ? 0xF027 : 0xF026)
  }
  func outGlyph(_ d: AudioDevice) -> UInt32 {
    if isHeadphones(d) { return d.transport == kAudioDeviceTransportTypeBluetooth ? 0xF00AF : 0xF02CB }
    if d.transport == kAudioDeviceTransportTypeHDMI || d.transport == kAudioDeviceTransportTypeDisplayPort { return 0xF0379 }
    return 0xF04C3
  }
  func inGlyph(_ d: AudioDevice) -> UInt32 {
    if d.transport == kAudioDeviceTransportTypeBluetooth { return 0xF00AF }
    if d.name.lowercased().contains("camera") { return 0xF0100 }
    return 0xF036C
  }
  func clean(_ n: String) -> String {
    Demo.name(n).replacingOccurrences(of: "MacBook Air ", with: "").replacingOccurrences(of: "MacBook Pro ", with: "")
  }

  var body: some View {
    PanelCard(width: 380) {
      OHero(icon: heroGlyph, iconOpacity: muted ? 0.5 : 1, title: "Audio", meta: audioMood(vol, muted: muted)) {
        OToggle(isOn: !muted) { on in Audio.setMuted(!on); muted = !on; push() }
          .help(muted ? "Unmute" : "Mute")
      }
      OSeparator()
      VStack(alignment: .leading, spacing: px(6)) {
        OSection("OUTPUT", value: "\(Int((vol * 100).rounded()))%", dimmed: muted)
        OSlider(value: $vol, dimmed: muted) { v in Audio.setVolume(v, input: false); push() }
          // follow changes made elsewhere (keyboard keys, Control Center) while the panel is open
          .onReceive(Levels.shared.$volume) { v in if abs(v - vol) > 0.004 { vol = v }; outID = Audio.defaultDevice(input: false) }
          .onReceive(Levels.shared.$muted) { m in if m != muted { muted = m } }
        ForEach(outs) { d in device(d, glyph: outGlyph(d), current: d.id == outID) {
          Audio.setDefault(d.id, input: false); outID = d.id; vol = Audio.volume(input: false); push()
        } }
      }
      if !ins.isEmpty {
        OSeparator()
        VStack(alignment: .leading, spacing: px(6)) {
          OSection("INPUT", value: "\(Int((micVol * 100).rounded()))%")
          OSlider(value: $micVol) { v in Audio.setVolume(v, input: true) }
          ForEach(ins) { d in device(d, glyph: inGlyph(d), current: d.id == inID) {
            Audio.setDefault(d.id, input: true); inID = d.id; micVol = Audio.volume(input: true)
          } }
        }
      }
    }
  }

  func device(_ d: AudioDevice, glyph: UInt32, current: Bool, action: @escaping () -> Void) -> some View {
    ORow(current: current, action: action) {
      Glyph(glyph, size: 14).frame(width: px(22))
      Text(clean(d.name)).font(T.font(12, current ? .bold : .regular)).lineLimit(1).padding(.leading, px(8))
      Spacer(minLength: 0)
    }
  }
  func push() { bar(["--trigger", "volume_change"]) }
}

// MARK: - Network

final class NetModel: ObservableObject {
  @Published var on = WiFi.powerOn
  @Published var ssid = WiFi.ssid
  @Published var ip = WiFi.ip
  @Published var router: String? = nil
  @Published var rssi = WiFi.rssi
  @Published var networks: [NetInfo] = []
  @Published var known: Set<String> = []
  @Published var scanning = false
  @Published var prompt: String? = nil          // SSID whose password row is open
  @Published var password = ""
  @Published var reveal = false
  @Published var status: [String: String] = [:] // SSID → "Connecting…" / "Wrong password" / …
  @Published var otherOpen = false              // the "Other network…" form (hidden networks)
  @Published var otherSSID = ""
  @Published var focusField = 0                 // bumped to move the cursor into a just-opened field
  private var ticks = 0
  @Published var ping = "--"
  @Published var loss = "--"
  @Published var lossBad = false
  @Published var rx = "--"
  @Published var tx = "--"
  @Published var rxTotal = "--"
  @Published var txTotal = "--"
  @Published var dns = ""
  @Published var dnsServers = ""
  @Published var dnsPending: String? = nil
  @Published var dnsError: String? = nil
  @Published var customOpen = false
  @Published var customText = ""
  private var last: (rx: UInt64, tx: UInt64, t: Date)? = nil
  private var timer: Timer?

  func start() {
    refresh()
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.sample() }
    sample()
  }
  func stop() { timer?.invalidate(); timer = nil; last = nil; prompt = nil; otherOpen = false; password = ""; otherSSID = "" }

  func refresh() {
    on = WiFi.powerOn; ssid = WiFi.ssid; ip = WiFi.ip; rssi = WiFi.rssi
    loadDns()
    known = Set((WiFi.iface?.configuration()?.networkProfiles.array as? [CWNetworkProfile] ?? []).compactMap { $0.ssid })
    if Demo.on {
      on = true; ssid = Demo.ssid; ip = "192.168.1.42"; rssi = -46; router = "192.168.1.1"
      known = Demo.known; networks = Demo.networks; ping = "3 ms"; loss = "0%"; lossBad = false
      return
    }
    DispatchQueue.global().async {
      let r = WiFi.router
      DispatchQueue.main.async { self.router = r; self.measurePing() }
    }
    scan()
  }
  func measurePing() {
    guard !Demo.on, let gw = router else { return }
    DispatchQueue.global().async {
      let out = run("/sbin/ping", ["-c", "3", "-i", "0.3", "-t", "3", "-q", gw])
      var p = "Timeout", l = "--"
      if let r = out.range(of: #"= [\d.]+/([\d.]+)/"#, options: .regularExpression) {
        let avg = out[r].split(separator: "/")[1]
        p = "\(Int((Double(avg) ?? 0).rounded())) ms"
      }
      if let r = out.range(of: #"([\d.]+)% packet loss"#, options: .regularExpression) {
        l = String(out[r].split(separator: "%")[0]).replacingOccurrences(of: ".0", with: "") + "%"
      }
      DispatchQueue.main.async { self.ping = p; self.loss = l; self.lossBad = l != "0%" && l != "--" }
    }
  }
  func sample() {
    // Rescan every 10 s while the panel is open, but not while a password is being typed
    ticks += 1
    if ticks % 10 == 0, prompt == nil, !otherOpen { scan() }
    guard let c = Self.counters() else { return }
    let now = Date()
    if let last {
      let dt = max(0.1, now.timeIntervalSince(last.t))
      rx = Self.rate(Double(c.rx &- last.rx) / dt); tx = Self.rate(Double(c.tx &- last.tx) / dt)
    }
    rxTotal = Self.bytes(Double(c.rx)); txTotal = Self.bytes(Double(c.tx))
    last = (c.rx, c.tx, now)
  }
  static func counters() -> (rx: UInt64, tx: UInt64)? {
    var ifap: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ifap) == 0, let first = ifap else { return nil }
    defer { freeifaddrs(ifap) }
    let name = WiFi.iface?.interfaceName ?? "en0"
    var p: UnsafeMutablePointer<ifaddrs>? = first
    while let a = p {
      if String(cString: a.pointee.ifa_name) == name, a.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
         let d = a.pointee.ifa_data?.assumingMemoryBound(to: if_data.self) {
        return (UInt64(d.pointee.ifi_ibytes), UInt64(d.pointee.ifi_obytes))
      }
      p = a.pointee.ifa_next
    }
    return nil
  }
  static func bytes(_ b: Double) -> String {
    let u = ["B", "KB", "MB", "GB", "TB"]; var v = b; var i = 0
    while v >= 1000 && i < u.count - 1 { v /= 1000; i += 1 }
    return String(format: i == 0 ? "%.0f %@" : "%.1f %@", v, u[i])
  }
  static func rate(_ b: Double) -> String { bytes(b) + "/s" }

  func scan() {
    guard on, !scanning else { return }
    scanning = true
    DispatchQueue.global().async {
      if Demo.on { DispatchQueue.main.async { self.networks = Demo.networks; self.scanning = false }; return }
      let nets = (try? WiFi.iface?.scanForNetworks(withSSID: nil)) ?? []
      var best: [String: CWNetwork] = [:]
      for n in nets { guard let s = n.ssid, !s.isEmpty else { continue }
        if (best[s]?.rssiValue ?? -999) < n.rssiValue { best[s] = n } }
      let list = best.values.map { NetInfo(ssid: $0.ssid, rssiValue: $0.rssiValue, secure: !$0.supportsSecurity(.none),
                                           enterprise: Self.isEnterprise($0)) }
      DispatchQueue.main.async { self.networks = list; self.scanning = false }
    }
  }
  var sorted: [NetInfo] {
    networks.sorted { a, b in
      let ac = a.ssid == ssid, bc = b.ssid == ssid
      if ac != bc { return ac }
      let ak = known.contains(a.ssid ?? ""), bk = known.contains(b.ssid ?? "")
      if ak != bk { return ak }
      return a.rssiValue > b.rssiValue
    }
  }
  /// Whether joining needs a username and certificates (802.1X), which only System Settings handles.
  static func isEnterprise(_ n: CWNetwork) -> Bool {
    let personal: [CWSecurity] = [.none, .WEP, .wpaPersonal, .wpaPersonalMixed, .wpa2Personal, .personal,
                                  .wpa3Personal, .wpa3Transition, .OWE, .oweTransition]
    if personal.contains(where: { n.supportsSecurity($0) }) { return false }
    return [.dynamicWEP, .wpaEnterprise, .wpaEnterpriseMixed, .wpa2Enterprise, .enterprise, .wpa3Enterprise]
      .contains { n.supportsSecurity($0) }
  }

  func openPrompt(_ s: String) {
    otherOpen = false
    prompt = prompt == s ? nil : s
    password = ""; reveal = false
    if prompt != nil { status[s] = nil; grabKeyboard() }
  }
  func openOther() {
    prompt = nil
    otherOpen.toggle(); otherSSID = ""; password = ""
    if otherOpen { grabKeyboard() }
  }
  private func grabKeyboard() {
    PanelController.shared.takeKeyboard()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.focusField += 1 }
  }

  /// Joins through networksetup, as System Settings does: the network and its password are saved,
  /// so macOS rejoins it later. (CoreWLAN's associate joins for this session only.) A known network
  /// joins with its saved password; if that fails, the password row opens.
  func join(_ s: String, password: String?) {
    guard !s.isEmpty else { return }
    status[s] = "Connecting…"
    let dev = WiFi.iface?.interfaceName ?? "en0"
    let known = self.known.contains(s)
    DispatchQueue.global().async {
      var args = ["-setairportnetwork", dev, s]
      if let pw = password, !pw.isEmpty { args.append(pw) }
      let out = Self.networksetup(args)
      let result = Self.joinResult(out, withPassword: password != nil)
      DispatchQueue.main.async {
        if let err = result {
          self.status[s] = err
          if password == nil && known && err != "Out of range" { self.openPrompt(s); self.status[s] = "Enter the password again" }
        } else {
          self.status[s] = nil; self.prompt = nil; self.otherOpen = false; self.password = ""
          self.refresh()
          DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.refresh() }   // IP arrives a moment later
        }
      }
    }
  }

  /// nil when networksetup joined; otherwise a short reason for the row.
  static func joinResult(_ out: String, withPassword: Bool) -> String? {
    let o = out.trimmingCharacters(in: .whitespacesAndNewlines)
    if o.isEmpty { return nil }
    if o.contains("Could not find network") { return "Out of range" }
    let code = o.range(of: #"-\d{4}"#, options: .regularExpression).map { String(o[$0]) } ?? ""
    switch code {
    case "-3924", "-3912", "-3911": return withPassword ? "Wrong password" : "Needs a password"
    case "-3905", "-3925": return "Timed out"
    default: return code.isEmpty ? "Couldn't connect" : "Couldn't connect (\(code))"
    }
  }

  /// networksetup's output, stdout and stderr together (it reports failures as text, exit code 0).
  /// The password is an argument, as networksetup takes no other way: it's visible to `ps` for the
  /// second the join takes, like `networksetup` typed in a terminal.
  static func networksetup(_ args: [String]) -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe; p.standardError = pipe
    do { try p.run() } catch { return "Error: \(error.localizedDescription)" }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return String(decoding: data, as: UTF8.self)
  }

  func disconnect() { WiFi.iface?.disassociate(); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.refresh() } }

  /// Removes a saved network. Changing the saved list needs an administrator, so macOS asks for
  /// your password, as System Settings does.
  func forget(_ s: String) {
    status[s] = "Forgetting…"
    let dev = WiFi.iface?.interfaceName ?? "en0"
    let quoted = { (v: String) in "\"" + v.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
    let src = "do shell script \"/usr/sbin/networksetup -removepreferredwirelessnetwork \" & quoted form of \(quoted(dev)) & \" \" & quoted form of \(quoted(s)) with administrator privileges"
    DispatchQueue.global().async {
      var err: NSDictionary?
      NSAppleScript(source: src)?.executeAndReturnError(&err)
      DispatchQueue.main.async {
        self.status[s] = err == nil ? nil : ((err?[NSAppleScript.errorNumber] as? Int) == -128 ? nil : "Couldn't forget")
        if err == nil, s == self.ssid { self.disconnect() } else { self.refresh() }
      }
    }
  }
}

let netPhrases = ["Wiring bits", "Handling packets", "Sorting frames", "Hauling bytes", "Routing crumbs", "Counting collisions", "Bending light"]

struct NetworkPanel: View {
  @ObservedObject var m: NetModel
  @FocusState private var focus: Field?
  enum Field { case password, ssid }
  func strengthGlyph(_ rssi: Int) -> UInt32 {
    let s = max(0, min(100, 2 * (rssi + 100)))
    let icons: [UInt32] = [0xF092F, 0xF091F, 0xF0922, 0xF0925, 0xF0928]
    return icons[s >= 60 ? 4 : s >= 50 ? 3 : s >= 40 ? 2 : s >= 15 ? 1 : 0]
  }
  var connected: Bool { m.on && m.ip != nil }

  var body: some View {
    PanelCard(width: 380, spacing: 12) {
      OHero(icon: connected ? strengthGlyph(m.rssi) : 0xF092E,
            title: connected ? (m.ssid ?? "Connected") : (m.on ? "Disconnected" : "Wi-Fi off"),
            meta: "Not connected", rotating: connected ? netPhrases : nil) {
        HStack(spacing: px(8)) {
          if connected {
            OIconButton(icon: 0xF0432, size: 17, help: "Share Wi-Fi (QR code)") {
              PanelController.shared.close()
              WifiQR.shared.show()
            }
            OIconButton(icon: 0xF04C5, size: 19.5, help: "Run a speed test") {
              PanelController.shared.close()
              SpeedTest.shared.show()
            }
          }
          OToggle(isOn: m.on) { v in
            WiFi.setPower(v); m.on = v
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { m.refresh() }
          }
          .help(m.on ? "Turn Wi-Fi off" : "Turn Wi-Fi on")
        }
      }

      if connected {
        Grid(alignment: .leading, horizontalSpacing: px(20), verticalSpacing: px(4)) {
          GridRow {
            OStat(label: "Ping", value: m.ping, valueColor: m.lossBad ? T.urgent : T.fg)
            OStat(label: "Packet Loss", value: m.loss, valueColor: m.lossBad ? T.urgent : T.fg)
          }
          GridRow { OStat(label: "Receiving", value: m.rx); OStat(label: "Sending", value: m.tx) }
          GridRow { OStat(label: "Downloaded", value: m.rxTotal); OStat(label: "Uploaded", value: m.txTotal) }
          GridRow {
            OStat(label: "IP Address", value: m.ip ?? "--").contentShape(Rectangle())
              .onTapGesture { if let ip = m.ip { copy(ip) } }.help("Copy IP")
            OStat(label: "Gateway", value: m.router ?? "--").contentShape(Rectangle())
              .onTapGesture { if let r = m.router { copy(r) } }.help("Copy gateway")
          }
        }
      }

      OSeparator()
      DNSSection(m: m)

      if m.on {
        OSeparator()
        networkList
      }
    }
    .onAppear { m.start() }
    .onDisappear { m.stop() }
  }

  var networkList: some View {
    let list = m.sorted
    let knownList = list.filter { m.known.contains($0.ssid ?? "") || $0.ssid == m.ssid }
    let other = list.filter { !(m.known.contains($0.ssid ?? "") || $0.ssid == m.ssid) }
    return VStack(alignment: .leading, spacing: px(4)) {
      if m.scanning && list.isEmpty { OSection("SCANNING WI-FI…") }
      ScrollView(.vertical, showsIndicators: false) {
        VStack(alignment: .leading, spacing: px(4)) {
          if !knownList.isEmpty { OSection("KNOWN NETWORKS") }
          ForEach(knownList, id: \.self) { n in row(n) }
          if !other.isEmpty { OSection("OTHER NETWORKS").padding(.top, knownList.isEmpty ? 0 : px(8)) }
          ForEach(other, id: \.self) { n in row(n) }
          if list.isEmpty && !m.scanning {
            Text(m.ssid == nil ? "Network names need Location access for BarPanel" : "No networks found")
              .font(T.font(11)).foregroundStyle(T.darker(1.5))
          }
          otherRow.padding(.top, px(4))
        }
      }
      .frame(maxHeight: px(252))
      .fixedSize(horizontal: false, vertical: list.count < 6)
    }
  }

  @ViewBuilder func row(_ n: NetInfo) -> some View {
    let s = n.ssid ?? "Hidden"
    let current = n.ssid == m.ssid && connected
    let secure = n.secure
    let enterprise = n.enterprise
    let known = m.known.contains(s)
    let st = m.status[s]
    let failed = st != nil && st != "Connecting…" && st != "Forgetting…"
    let color: Color = failed ? T.urgent : (current || st != nil ? T.fg : T.darker(1.5))
    VStack(spacing: px(6)) {
      ORow(current: current, vPad: 6, hPad: 10, action: {
        if current { m.disconnect() }
        else if enterprise && !known { openWifiSettings() }
        else if secure && !known { m.openPrompt(s) }
        else { m.join(s, password: nil) }
      }) {
        Glyph(strengthGlyph(n.rssiValue), size: 14, color: color)
        VStack(alignment: .leading, spacing: px(1)) {
          Text(s).font(T.font(12)).foregroundStyle(T.fg).lineLimit(1)
          if let line = st ?? (current ? "Connected" : (enterprise && !known ? "Needs a username · opens Settings" : nil)) {
            Text(line).font(T.font(10)).foregroundStyle(failed ? T.urgent : color)
          }
        }
        .padding(.leading, px(10))
        Spacer(minLength: 0)
        if known {
          OIconButton(icon: 0xF01B4, size: 12, help: "Forget this network") { m.forget(s) }
        }
        if secure { Glyph(0xF033E, size: 13, color: T.dim).frame(width: px(22)) }
      }
      if m.prompt == s && !current {
        passwordField { m.join(s, password: m.password) } cancel: { m.prompt = nil }
          .padding(.horizontal, px(10))
      }
    }
  }

  /// The "Other network…" row: join a hidden network by its name.
  @ViewBuilder var otherRow: some View {
    let s = m.otherSSID.trimmingCharacters(in: .whitespaces)
    let st = s.isEmpty ? nil : m.status[s]
    VStack(alignment: .leading, spacing: px(6)) {
      ORow(current: false, vPad: 6, hPad: 10, action: { m.openOther() }) {
        Glyph(0xF0415, size: 14, color: T.darker(1.5))   // nf-md-plus
        Text("Other network…").font(T.font(12)).foregroundStyle(T.darker(1.5)).padding(.leading, px(10))
        Spacer(minLength: 0)
      }
      if m.otherOpen {
        TextField("Network name", text: $m.otherSSID)
          .textFieldStyle(.plain).font(T.font(12))
          .padding(.horizontal, px(8)).frame(height: px(28))
          .overlay(Rectangle().strokeBorder(T.fg.opacity(0.4), lineWidth: 1))
          .focused($focus, equals: .ssid)
          .onSubmit { focus = .password }
          .padding(.horizontal, px(10))
        passwordField(placeholder: "Password (empty if open)") { m.join(s, password: m.password.isEmpty ? nil : m.password) }
          cancel: { m.otherOpen = false }
          .padding(.horizontal, px(10))
        if let st {
          Text(st).font(T.font(10)).foregroundStyle(st == "Connecting…" ? T.fg : T.urgent).padding(.horizontal, px(10))
        }
      }
    }
    .onChange(of: m.focusField) { _ in if m.otherOpen { focus = .ssid } }
  }

  func passwordField(placeholder: String = "Password", join: @escaping () -> Void, cancel: @escaping () -> Void) -> some View {
    HStack(spacing: px(2)) {
      Group {
        if m.reveal { TextField(placeholder, text: $m.password) } else { SecureField(placeholder, text: $m.password) }
      }
      .textFieldStyle(.plain).font(T.font(12))
      .padding(.horizontal, px(8)).frame(height: px(28))
      .overlay(Rectangle().strokeBorder(T.fg.opacity(0.4), lineWidth: 1))
      .focused($focus, equals: .password)
      .onSubmit(join)
      OIconButton(icon: m.reveal ? 0xF0209 : 0xF0208, help: m.reveal ? "Hide password" : "Show password") {
        m.reveal.toggle(); focus = .password
      }
      OIconButton(icon: 0xF012C, help: "Connect", action: join)
      OIconButton(icon: 0x2715, size: 11, help: "Cancel", action: cancel)
    }
    .onChange(of: m.focusField) { _ in if m.prompt != nil { focus = .password } }
  }

  func openWifiSettings() {
    PanelController.shared.close()
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!)
  }
}

// MARK: - Bluetooth

final class BTModel: ObservableObject {
  @Published var on = Bluetooth.powerOn
  @Published var devices: [IOBluetoothDevice] = Bluetooth.paired
  @Published var busy: [String: String] = [:]
  func refresh() { on = Bluetooth.powerOn; devices = Bluetooth.paired.filter { ($0.name ?? "").count > 0 } }
  func toggle(_ d: IOBluetoothDevice) {
    let id = d.addressString ?? ""
    busy[id] = d.isConnected() ? "Disconnecting…" : "Connecting…"
    DispatchQueue.global().async {
      if d.isConnected() { d.closeConnection() } else { d.openConnection() }
      DispatchQueue.main.async { self.busy[id] = nil; self.refresh(); pushBluetooth() }
    }
  }
}

let btPhrases = ["Untangling wires", "Streaming vikings", "Pairing mysteries", "Herding headsets", "Taming radios",
                 "Summoning speakers", "Wrangling codecs", "Polishing packets"]

struct BluetoothPanel: View {
  @ObservedObject var m: BTModel
  var body: some View {
    let connected = m.devices.filter { $0.isConnected() }.sorted { ($0.name ?? "") < ($1.name ?? "") }
    let paired = m.devices.filter { !$0.isConnected() }.sorted { ($0.name ?? "") < ($1.name ?? "") }
    PanelCard(width: 380) {
      OHero(icon: m.on ? (connected.isEmpty ? 0xF00AF : 0xF00B1) : 0xF00B2, iconOpacity: m.on ? 1 : 0.5,
            title: "Bluetooth", meta: "Turned off", rotating: m.on ? btPhrases : nil) {
        OToggle(isOn: m.on) { v in
          Bluetooth.setPower(v); m.on = v
          DispatchQueue.main.asyncAfter(deadline: .now() + 1) { m.refresh(); pushBluetooth() }
        }
        .help(m.on ? "Turn Bluetooth off" : "Turn Bluetooth on")
      }
      OSeparator()
      if m.on && !connected.isEmpty {
        VStack(alignment: .leading, spacing: px(4)) {
          OSection("CONNECTED").padding(.bottom, px(6))
          ForEach(connected, id: \.addressString) { d in row(d, known: true) }
        }
        if !paired.isEmpty { OSeparator() }
      }
      if m.on && !paired.isEmpty {
        ScrollView(.vertical, showsIndicators: false) {
          VStack(alignment: .leading, spacing: px(4)) {
            OSection("PAIRED").padding(.bottom, px(6))
            ForEach(paired, id: \.addressString) { d in row(d, known: true) }
          }
        }
        .frame(maxHeight: px(400))
        .fixedSize(horizontal: false, vertical: paired.count < 10)
      }
      if !m.on || m.devices.isEmpty {
        Text(m.on ? "No paired devices — pair new ones in Bluetooth settings" : "Turn Bluetooth on to connect devices")
          .font(T.font(11)).foregroundStyle(T.darker(1.5))
      }
    }
    .onAppear { m.refresh() }
  }

  func row(_ d: IOBluetoothDevice, known: Bool) -> some View {
    let isOn = d.isConnected()
    let st = m.busy[d.addressString ?? ""] ?? (isOn ? "Connected" : nil)
    return ORow(current: isOn, vPad: 6, hPad: 10, action: { m.toggle(d) }) {
      Glyph(isOn ? 0xF00B1 : 0xF00AF, size: 16, color: isOn || m.busy[d.addressString ?? ""] != nil ? T.fg : T.darker(1.5))
      VStack(alignment: .leading, spacing: px(1)) {
        Text(Demo.name(d.name ?? "Device")).font(T.font(12)).lineLimit(1)
        if let st { Text(st).font(T.font(10)).foregroundStyle(isOn ? T.fg : T.darker(1.5)) }
      }
      .padding(.leading, px(10))
      Spacer(minLength: 0)
    }
    .help(isOn ? "Disconnect" : "Connect")
  }
}

// MARK: - Power (battery)

let chargingPhrases = ["Pumping power", "Injecting electrons", "Pouring juice", "Amassing watts", "Hoarding joules",
                       "Sucking volts", "Topping reserves", "Soaking amps", "Inhaling kilowatts"]
let dischargingPhrases = ["Slurping power", "Spending joules", "Draining watts", "Burning electrons", "Sipping juice",
                          "Spending coulombs", "Bleeding amps", "Guzzling volts", "Munching reserves"]

struct PowerPanel: View {
  @Local private var b = BatteryInfo.read()
  @Local private var extra = BatteryExtra()
  @Local private var pulse = false
  private let tick = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

  var glyph: UInt32 {
    let i = max(0, min(9, b.percent / 10))
    let dis: [UInt32] = [0xF007A, 0xF007B, 0xF007C, 0xF007D, 0xF007E, 0xF007F, 0xF0080, 0xF0081, 0xF0082, 0xF0079]
    let chg: [UInt32] = [0xF089C, 0xF0086, 0xF0087, 0xF0088, 0xF089D, 0xF0089, 0xF089E, 0xF008A, 0xF008B, 0xF0085]
    if b.fullyCharged || (b.external && b.percent >= 100) { return 0xF0085 }
    return b.external ? (b.charging ? chg[i] : dis[i]) : dis[i]
  }
  var holding: Bool { b.external && !b.charging && b.percent < 100 }

  var body: some View {
    PanelCard(width: 380) {
      OHero(icon: glyph, title: "Battery",
            meta: holding ? "Holding at \(b.percent)%" : (b.percent >= 100 && b.external ? "Fully charged" : ""),
            rotating: holding || (b.percent >= 100 && b.external) ? nil : (b.charging ? chargingPhrases : dischargingPhrases)) {
        Text("\(b.percent)%").font(T.font(28, .bold)).padding(.leading, px(10))
      }
      batteryBar
      HStack(alignment: .top, spacing: px(20)) {
        VStack(spacing: px(4)) {
          OStat(label: "Battery size", value: size)
          OStat(label: "Battery health", value: extra.health ?? b.health.map { String(format: "%.0f%%", min(1.0, $0) * 100) } ?? "—")
          OStat(label: "Charge cycles", value: b.cycles > 0 ? "\(b.cycles)" : "—")
        }
        VStack(spacing: px(4)) {
          OStat(label: holding ? "Charge limit" : (b.charging ? "Time to full" : "Time left"),
                value: holding ? "\(b.percent)%" : (b.minutesLeft.map(fmtMinutes) ?? "-"))
          OStat(label: holding ? "Battery state" : (b.charging ? "Charging" : "Discharging"),
                value: holding ? "Holding" : (b.watts.map { String(format: "%.1fW", abs($0)) } ?? "-"))
          OStat(label: "Condition", value: extra.condition ?? "—")
        }
      }
      OSeparator()
      VStack(alignment: .leading, spacing: px(10)) {
        OSection("POWER PROFILE")
        HStack(spacing: px(6)) {
          OPill(icon: 0xF032A, title: "Low Power", active: b.lowPower) { setLowPower(true) }
          OPill(icon: 0xF029A, title: "Automatic", active: !b.lowPower) { setLowPower(false) }
        }
      }
    }
    .onReceive(tick) { _ in b = BatteryInfo.read() }
    .onAppear {
      DispatchQueue.global().async { let e = BatteryExtra.load(); DispatchQueue.main.async { extra = e } }
      withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) { pulse = true }
    }
  }

  var size: String {
    guard b.designmAh > 0 else { return "—" }
    return String(format: "%.1fWh", Double(b.designmAh) * (b.voltage ?? 11.4) / 1000)
  }

  var batteryBar: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(T.fg.opacity(0.12)).frame(height: px(8))
        Capsule().fill(T.fg).frame(width: max(px(8), g.size.width * Double(b.percent) / 100), height: px(8))
          .opacity(b.charging && b.percent < 100 ? (pulse ? 0.55 : 1) : 1)
      }
      .frame(maxHeight: .infinity)
    }
    .frame(height: px(12))
  }

  func setLowPower(_ on: Bool) {
    guard on != b.lowPower else { return }
    DispatchQueue.global().async {
      appleScript("do shell script \"pmset -a lowpowermode \(on ? 1 : 0)\" with administrator privileges")
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { b = BatteryInfo.read() }
    }
  }
}

// MARK: - Monitor (display)

struct DisplayMode: Hashable { let mode: CGDisplayMode; let w: Int; let h: Int
  static func == (a: DisplayMode, b: DisplayMode) -> Bool { a.w == b.w && a.h == b.h }
  func hash(into h: inout Hasher) { h.combine(w); h.combine(self.h) }
}

enum Displays {
  static var id: CGDirectDisplayID { CGMainDisplayID() }
  static var current: CGDisplayMode? { CGDisplayCopyDisplayMode(id) }
  /// "Looks like" sizes for the main display (HiDPI, same aspect, usable), smallest first, up to 5.
  static func options() -> [DisplayMode] {
    let opts = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
    guard let all = CGDisplayCopyAllDisplayModes(id, opts) as? [CGDisplayMode], let cur = current else { return [] }
    let aspect = Double(cur.pixelWidth) / Double(cur.pixelHeight)
    var seen = Set<DisplayMode>()
    for m in all where m.isUsableForDesktopGUI() && m.pixelWidth == m.width * 2
      && abs(Double(m.width) / Double(m.height) - aspect) < 0.02 && m.width >= 1000 {
      seen.insert(DisplayMode(mode: m, w: m.width, h: m.height))
    }
    let sorted = seen.sorted { $0.w < $1.w }
    if sorted.count <= 5 { return sorted }
    // keep the current one and spread the rest
    let step = Double(sorted.count - 1) / 4
    var pick = (0 ..< 5).map { sorted[Int((Double($0) * step).rounded())] }
    if !pick.contains(where: { $0.w == cur.width }), let c = sorted.first(where: { $0.w == cur.width }) { pick[2] = c }
    return Array(Set(pick)).sorted { $0.w < $1.w }
  }
  static func set(_ m: DisplayMode) {
    var cfg: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&cfg) == .success else { return }
    CGConfigureDisplayWithDisplayMode(cfg, id, m.mode, nil)
    CGCompleteDisplayConfiguration(cfg, .permanently)
  }
  static var specs: String {
    guard let m = current else { return "" }
    var parts = ["\(m.pixelWidth)×\(m.pixelHeight)", "\(Int(m.refreshRate > 0 ? m.refreshRate.rounded() : 60)) Hz"]
    let mm = CGDisplayScreenSize(id)
    if mm.width > 0 { parts.append("\(Int((Double(m.pixelWidth) / (mm.width / 25.4)).rounded())) ppi") }
    return parts.joined(separator: " · ")
  }
}

struct DisplayPanel: View {
  @Local private var bright = Display.brightness ?? 0.5
  @Local private var modes = Displays.options()
  @Local private var curW = Displays.current?.width ?? 0
  var body: some View {
    let builtIn = CGDisplayIsBuiltin(Displays.id) != 0
    PanelCard(width: 380) {
      OHero(icon: builtIn ? 0xF0322 : 0xF0379,
            title: builtIn ? "Built-in Display" : (NSScreen.main?.localizedName ?? "Display"),
            meta: Displays.specs, uppercase: false)
      if Display.brightness != nil {
        OSeparator()
        VStack(alignment: .leading, spacing: px(6)) {
          OSection("BRIGHTNESS", value: "\(Int((bright * 100).rounded()))%")
          OSlider(value: $bright, range: 0.01 ... 1, step: 0.01) { Display.setBrightness($0); pushBrightness() }
            .onReceive(Levels.shared.$brightness) { b in if abs(b - bright) > 0.004 { bright = b } }
        }
      }
      if modes.count > 1 {
        OSeparator()
        VStack(alignment: .leading, spacing: px(6) + px(13)) {
          OSection("RESOLUTION", value: modes.first { $0.w == curW }.map { "\($0.w)×\($0.h)" } ?? "\(curW)")
          HStack(spacing: px(3)) {
            ForEach(modes, id: \.self) { m in
              OPill(title: "\(m.w)×\(m.h)", active: m.w == curW, font: 10, padX: 4) {
                Displays.set(m); curW = m.w
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { PanelController.shared.close() }
              }
            }
          }
          .padding(.bottom, px(13))
        }
      }
    }
  }
}

// MARK: - Weather (not on the bar; kept for the command)

struct WeatherPanel: View {
  @ObservedObject var w = Weather.shared
  var body: some View {
    PanelCard(width: 380) {
      OHero(icon: Weather.glyph(w.code, day: w.isDay), title: w.temp.map { "\(Int($0.rounded()))°" } ?? "Weather",
            meta: w.temp != nil ? Weather.describe(w.code) : (w.status ?? "Loading…"))
    }
  }
}

// MARK: - helpers

func openPane(_ id: String) {
  PanelController.shared.close()
  sh("open 'x-apple.systempreferences:\(id)'")
}
func copy(_ s: String) {
  NSPasteboard.general.clearContents()
  NSPasteboard.general.setString(s, forType: .string)
}
