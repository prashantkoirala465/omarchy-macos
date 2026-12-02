import CoreWLAN
import AppKit
import SwiftUI
import IOBluetooth

// barpanel — native dropdown panels for the SketchyBar top bar.
//   barpanel --server            run the panel host (launchd runs this)
//   barpanel toggle <panel>      clock | audio | network | bluetooth | power | display | weather | media | agents | themes
//   barpanel close | refresh | night | awake | volume +5|-5 | brightness +|-

let kCommand = Notification.Name("local.barpanel.command")
let args = Array(CommandLine.arguments.dropFirst())

if args.first == "render-wallpaper", args.count == 5 {
  _ = NSApplication.shared
  exit(Wallpaper.render(to: args[1], bg: args[2], bg2: args[3], accent: args[4]) ? 0 : 1)
}
if args.first == "render-preview", args.count == 4 {
  _ = NSApplication.shared
  exit(ThemePreview.render(palette: args[1], wallpaper: args[2], out: args[3]) ? 0 : 1)
}
if args.first == "kbd", args.count == 2 {
  // Keyboard backlight: `kbd +` / `kbd -` (steps of 1/16, like macOS), or `kbd 0.5`.
  let cur = KBGetBrightness()
  guard cur >= 0 else { print("keyboard backlight not available"); exit(1) }
  let step: Float = 1.0 / 16
  let target: Float = args[1] == "+" ? cur + step : (args[1] == "-" ? cur - step : (Float(args[1]) ?? cur))
  _ = KBSetBrightness(target)
  let pct = Int((KBGetBrightness() * 100).rounded())
  print(pct)
  DistributedNotificationCenter.default().postNotificationName(kCommand, object: "osd keyboard \(pct)",
                                                               userInfo: nil, deliverImmediately: true)
  exit(0)
}
if args.first == "wifi-icon" {
  // Omarchy's signal glyphs; strength ≈ NetworkManager's 2 × (RSSI + 100).
  if let i = CWWiFiClient.shared().interface(), i.powerOn(), i.rssiValue() != 0 {
    let strength = max(0, min(100, 2 * (i.rssiValue() + 100)))
    let icons: [UInt32] = [0xF092F, 0xF091F, 0xF0922, 0xF0925, 0xF0928]
    print(G(icons[strength >= 60 ? 4 : strength >= 50 ? 3 : strength >= 40 ? 2 : strength >= 15 ? 1 : 0]))
  } else { print(G(0xF092E)) }
  exit(0)
}
if args.first == "volume-icon" {
  print(G(volumeGlyph())); exit(0)
}
if args.first == "demo" {
  // Sample data in the panels, for screenshots (see Demo in System.swift)
  let on = args.count > 1 ? args[1] == "on" : !Demo.on
  if on {
    try? FileManager.default.createDirectory(at: Demo.flag.deletingLastPathComponent(), withIntermediateDirectories: true)
    FileManager.default.createFile(atPath: Demo.flag.path, contents: nil)
  } else { try? FileManager.default.removeItem(at: Demo.flag) }
  DistributedNotificationCenter.default().postNotificationName(kCommand, object: "demo-changed", userInfo: nil, deliverImmediately: true)
  print("demo \(on ? "on" : "off")"); exit(0)
}
if args.first != "--server" {
  guard !args.isEmpty else {
    print("usage: barpanel toggle <clock|audio|network|bluetooth|power|display|weather|media|agents|themes> | close | refresh | night | awake | volume ±N | brightness ±")
    exit(0)
  }
  DistributedNotificationCenter.default().postNotificationName(kCommand, object: args.joined(separator: " "),
                                                               userInfo: nil, deliverImmediately: true)
  exit(0)
}

// MARK: - Bar state pushes

let stateDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cache/barpanel")
let HIDDEN = "0x00000000"

func pushIndicators() {
  DispatchQueue.main.async {
    let night = Display.nightShift
    try? FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
    try? "night=\(night ? 1 : 0)\n".write(to: stateDir.appendingPathComponent("state"), atomically: true, encoding: .utf8)
    bar(["--set", "ind.night", "icon.color=\(Palette.shared.argb("foreground", 0xCBE0F0, alpha: "00"))"]); _ = night
  }
}
func pushBluetooth() {
  DispatchQueue.main.async {
    let on = Bluetooth.powerOn
    let connected = on && Bluetooth.paired.contains { $0.isConnected() }
    bar(["--set", "bluetooth", "icon=\(G(on ? (connected ? 0xF00B1 : 0xF00AF) : 0xF00B2))",
         "icon.color=\(Palette.shared.argb("foreground", 0xCBE0F0, alpha: on ? "ff" : "80"))"])
  }
}
/// The bar's weather icon (hidden until hovered, like the night light: weather.sh shows it). The
/// state file holds the summary line; weather.sh reads whether there's a report from it.
func pushWeather() {
  let w = Weather.shared
  try? FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
  let f = stateDir.appendingPathComponent("weather")
  if w.now != nil { try? (w.statusLine + "\n").write(to: f, atomically: true, encoding: .utf8) }
  else if !FileManager.default.fileExists(atPath: f.path) { FileManager.default.createFile(atPath: f.path, contents: nil) }
  bar(["--set", "weather", "icon=\(G(w.glyph))"])
}
/// Omarchy's speaker glyphs; the headphones glyph for headphone and Bluetooth outputs.
func volumeGlyph() -> UInt32 {
  let out = Audio.defaultDevice(input: false)
  let dev = Audio.devices(input: false).first { $0.id == out }
  let name = dev?.name.lowercased() ?? ""
  let v = Audio.volume(input: false)
  if ["headphone", "airpods", "buds", "beats", "headset"].contains(where: name.contains) || dev?.transport == kAudioDeviceTransportTypeBluetooth { return 0xF02CB }
  if Audio.muted || v <= 0 { return 0xEEE8 }
  return v >= 0.67 ? 0xF028 : v >= 0.34 ? 0xF027 : 0xF026
}
/// The bar's volume icon, set from here (on every volume, mute or output change and after each bar
/// reload) rather than by a script: launching `barpanel volume-icon` from the bar's config could
/// take seconds during a theme switch, and a reload then left the icon blank.
func pushVolume() { bar(["--set", "volume", "icon=\(G(volumeGlyph()))"]) }

func pushBrightness() {
  let b = Display.brightness ?? 0.5
  _ = b; bar(["--set", "display", "icon=\(G(NSScreen.screens.count > 1 ? 0xF037A : 0xF0379))"])
}
// MARK: - Panel window

final class KeyPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

final class Host: NSHostingView<AnyView> {
  var onResize: (() -> Void)?
  override func invalidateIntrinsicContentSize() {
    super.invalidateIntrinsicContentSize()
    DispatchQueue.main.async { [weak self] in self?.onResize?() }
  }
}

final class PanelController {
  static let shared = PanelController()

  let calendar = CalendarModel()
  let net = NetModel()
  let bt = BTModel()

  private var window: KeyPanel?
  private var scrim: NSWindow?
  private var host: Host?
  private(set) var current: String?
  private var anchorX: CGFloat = 0
  private var screen: NSScreen?
  private var lastClosed: (String, Date)?
  private var monitors: [Any] = []
  private var scrollAccum: CGFloat = 0
  private var previousApp: NSRunningApplication?   // app to hand focus back to (see takeKeyboard)

  /// Panels open without activating BarPanel, so the app underneath keeps focus. A password field
  /// can't take keystrokes that way (macOS sends secure input only to the active app), so a panel
  /// that needs typing calls this: BarPanel comes forward, and closing the panel gives focus back.
  func takeKeyboard() {
    guard let w = window else { return }
    if !NSApp.isActive {
      previousApp = NSWorkspace.shared.frontmostApplication
      NSApp.activate(ignoringOtherApps: true)
    }
    w.makeKey()
  }

  let barHeight: CGFloat = 28
  var centers: [String: CGFloat] = [:]   // bar item x-centers, cached (querying costs ~80ms)
  func warmCenters() {
    DispatchQueue.global().async { [weak self] in
      guard let self else { return }
      var c: [String: CGFloat] = [:]
      for item in Set(self.items.values) { if let x = self.itemCenterX(item, nearMouse: false) { c[item] = x } }
      DispatchQueue.main.async { self.centers.merge(c) { $1 } }
    }
  }
  let gap: CGFloat = 5   // Omarchy gapsOut
  let items = ["clock": "clock", "audio": "volume", "network": "wifi", "bluetooth": "bluetooth",
               "power": "battery", "display": "display", "weather": "weather", "media": "media", "agents": "agents"]

  func toggle(_ name: String) {
    if current == name { close(); return }
    if let (n, t) = lastClosed, n == name, Date().timeIntervalSince(t) < 0.35 { return }
    open(name)
  }

  func view(_ name: String) -> AnyView? {
    switch name {
    case "clock": calendar.today(); return AnyView(ClockPanel(m: calendar))
    case "audio": return AnyView(AudioPanel())
    case "network": return AnyView(NetworkPanel(m: net))
    case "bluetooth": return AnyView(BluetoothPanel(m: bt))
    case "power": return AnyView(PowerPanel())
    case "display": return AnyView(DisplayPanel())
    case "weather": return AnyView(WeatherPanel())
    case "themes": return AnyView(ThemesPanel())
    case "media": MediaModel.shared.poll(); return AnyView(MediaPanel(m: MediaModel.shared))
    case "agents": return AnyView(AgentsPanel(m: AgentsModel.shared))
    default: return nil
    }
  }

  func open(_ name: String) {
    close(animated: false)
    guard let v = view(name) else { return }
    current = name

    // Find the bar item's center on the screen under the mouse.
    let mouse = NSEvent.mouseLocation
    screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    anchorX = mouse.x
    if let item = items[name] {
      if let x = centers[item] { anchorX = x }
      DispatchQueue.global().async { [weak self] in      // refresh for next time; re-anchor if it moved
        guard let self, let x = self.itemCenterX(item) else { return }
        DispatchQueue.main.async {
          self.centers[item] = x
          if self.current == name, abs(self.anchorX - x) > 1 { self.anchorX = x; self.layout() }
        }
      }
    }

    let host = Host(rootView: AnyView(v.padding(14)))   // room for the shadow
    host.onResize = { [weak self] in self?.layout() }
    self.host = host

    let w = KeyPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.hasShadow = false   // Omarchy panels are flat
    w.level = .popUpMenu
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    w.isReleasedWhenClosed = false
    w.contentView = host
    window = w

    if name == "themes", let s = screen {
      let sc = NSWindow(contentRect: s.frame, styleMask: [.borderless], backing: .buffered, defer: false)
      sc.isOpaque = false
      let bgHex = Palette.shared.hex("background", 0x011423)
      sc.backgroundColor = NSColor(srgbRed: CGFloat((bgHex >> 16) & 0xff) / 255, green: CGFloat((bgHex >> 8) & 0xff) / 255,
                                   blue: CGFloat(bgHex & 0xff) / 255, alpha: 0.5)
      sc.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue - 1)
      sc.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
      sc.isReleasedWhenClosed = false
      sc.alphaValue = 0
      sc.orderFrontRegardless()
      NSAnimationContext.runAnimationGroup { $0.duration = 0.1; sc.animator().alphaValue = 1 }
      scrim = sc
    }

    layout()
    w.makeKeyAndOrderFront(nil)
    w.orderFrontRegardless()
    if let item = items[name] { bar(["--set", item, "background.drawing=on", "background.color=\(Palette.shared.argb("accent", 0x0FC5ED, alpha: "e6"))"]) }
    // the weather icon is hidden until hovered: keep it shown while its panel is open
    if name == "weather" { bar(["--set", "weather", "icon.color=\(Palette.shared.argb("foreground", 0xCBE0F0))"]) }
    installMonitors()
  }

  func layout() {
    guard let w = window, let host, let s = screen else { return }
    let size = host.fittingSize
    var x: CGFloat, y: CGFloat
    if current == "themes" {
      x = s.frame.midX - size.width / 2
      y = s.frame.maxY - s.frame.height * 0.22 - size.height
    } else {
      x = anchorX - size.width / 2
      x = max(s.frame.minX + 4, min(s.frame.maxX - size.width - 4, x))
      y = s.frame.maxY - max(barHeight, s.safeAreaInsets.top) - gap + 14 - size.height   // +14: shadow padding; safeAreaInsets.top = notch height, the bar grows to match it
    }
    w.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    w.invalidateShadow()
  }

  func itemCenterX(_ item: String, nearMouse: Bool = true) -> CGFloat? {
    let out = run("/opt/homebrew/bin/sketchybar", ["--query", item])
    guard let d = out.data(using: .utf8),
          let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
          let rects = j["bounding_rects"] as? [String: [String: Any]] else { return nil }
    let mouseCG = NSEvent.mouseLocation.x
    let centers: [CGFloat] = rects.values.compactMap { r in
      guard let o = r["origin"] as? [Double], let sz = r["size"] as? [Double], o.count == 2, sz.count == 2 else { return nil }
      return CGFloat(o[0] + sz[0] / 2)
    }
    return nearMouse ? centers.min { abs($0 - mouseCG) < abs($1 - mouseCG) } : centers.first
  }

  private func installMonitors() {
    removeMonitors()
    if let g = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
      self?.close(outside: true)
    }) { monitors.append(g) }
    if let l = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .scrollWheel, .leftMouseDown], handler: { [weak self] ev in
      guard let self else { return ev }
      if ev.type == .leftMouseDown, ev.window === self.scrim { self.close(); return nil }
      if ev.type == .scrollWheel, self.current == "clock" {
        if !ev.momentumPhase.isEmpty { return nil }               // ignore inertia
        self.scrollAccum += ev.hasPreciseScrollingDeltas ? ev.scrollingDeltaY : ev.scrollingDeltaY * 30
        if abs(self.scrollAccum) >= 30 {
          self.calendar.step(self.scrollAccum > 0 ? -1 : 1)
          self.scrollAccum = 0
        }
        return nil
      }
      if ev.type == .keyDown {
        if ev.keyCode == 53 { self.close(); return nil }        // esc
        if self.current == "clock" {
          switch ev.keyCode {
          case 123: self.calendar.step(-1); return nil
          case 124: self.calendar.step(1); return nil
          case 17, 36, 49: self.calendar.today(); return nil  // t, return, space
          case 125: self.calendar.stepYear(1); return nil      // ↓ next year
          case 126: self.calendar.stepYear(-1); return nil     // ↑ previous year
          case 13: self.calendar.toggleWeekStart(); return nil  // w
          default: break
          }
        }
      }
      return ev
    }) { monitors.append(l) }
  }
  private func removeMonitors() { monitors.forEach(NSEvent.removeMonitor); monitors = [] }

  func close(animated: Bool = true, outside: Bool = false) {
    guard let w = window else { return }
    if outside, let c = current { lastClosed = (c, Date()) }
    if let c = current, let item = items[c] { bar(["--set", item, "background.drawing=off"]) }
    if current == "weather" { bar(["--set", "weather", "icon.color=\(HIDDEN)"]); Weather.shared.cancelEditing() }
    removeMonitors()
    // Give focus back after typing in a panel, unless a click elsewhere already chose the next app
    if let p = previousApp { previousApp = nil; if !outside && NSApp.isActive { p.activate() } }
    current = nil
    window = nil
    host = nil
    let sc = scrim; scrim = nil
    if animated {
      NSAnimationContext.runAnimationGroup({ ctx in
        ctx.duration = 0.08
        w.animator().alphaValue = 0
        sc?.animator().alphaValue = 0
      }, completionHandler: { w.orderOut(nil); sc?.orderOut(nil) })
    } else { w.orderOut(nil); sc?.orderOut(nil) }
  }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
  var timers: [Timer] = []
  var btNote: IOBluetoothUserNotification?

  func applicationDidFinishLaunching(_ n: Notification) {
    DistributedNotificationCenter.default().addObserver(self, selector: #selector(command(_:)), name: kCommand, object: nil,
                                                        suspensionBehavior: .deliverImmediately)
    pushIndicators(); pushBluetooth(); pushBrightness(); PanelController.shared.warmCenters()
    MediaModel.shared.start()
    AgentsModel.shared.start()
    Levels.shared.start()
    pushVolume()
    Weather.shared.onUpdate = { pushWeather() }
    Weather.shared.start()
    timers.append(Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in pushIndicators(); pushBluetooth(); pushBrightness(); PanelController.shared.warmCenters() })
    btNote = IOBluetoothDevice.register(forConnectNotifications: self, selector: #selector(btConnected(_:device:)))
    NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
      pushIndicators(); pushBluetooth()
      DispatchQueue.main.asyncAfter(deadline: .now() + 5) { Weather.shared.refresh() }   // after Wi-Fi rejoins
    }
  }

  @objc func btConnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
    pushBluetooth()
    device.register(forDisconnectNotification: self, selector: #selector(btDisconnected(_:device:)))
  }
  @objc func btDisconnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) { pushBluetooth() }

  @objc func command(_ n: Notification) {
    guard let s = n.object as? String else { return }
    let p = s.split(separator: " ").map(String.init)
    DispatchQueue.main.async {
      switch p.first {
      case "toggle": if p.count > 1 { PanelController.shared.toggle(p[1]) }
      case "close": PanelController.shared.close()
      case "demo-changed": Weather.shared.refresh()   // demo mode: Lisbon, never your own city
      case "refresh": pushIndicators(); pushBluetooth(); pushBrightness(); pushVolume(); PanelController.shared.warmCenters()
      case "night": Display.setNightShift(!Display.nightShift); pushIndicators()
      case "volume":
        let d = Double(p.count > 1 ? p[1] : "5") ?? 5
        Audio.setVolume(Audio.volume(input: false) + d / 100, input: false)
      case "brightness":
        let up = p.count > 1 && p[1] == "+"
        Display.setBrightness((Display.brightness ?? 0.5) + (up ? 0.0625 : -0.0625)); pushBrightness()
      case "theme":
        Palette.shared.reload()
        pushWeather()
        let open = PanelController.shared.current
        PanelController.shared.close(animated: false)
        pushIndicators(); pushBluetooth(); pushBrightness(); pushVolume()
        if let open { PanelController.shared.open(open) }
      case "media": if p.count > 1 { MediaModel.shared.action(p[1]) }
      case "agents": AgentsModel.shared.refresh()
      case "weather":   // weather refresh | status (Omarchy's middle and right click) | edit (set the city)
        if p.count > 1, p[1] == "edit" {
          if PanelController.shared.current != "weather" { PanelController.shared.open("weather") }
          Weather.shared.startEditing()
          PanelController.shared.takeKeyboard()
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { Weather.shared.focusField += 1 }
        } else if p.count > 1, p[1] == "status" {
          let script = "display notification (item 1 of argv) with title \"Weather\""
          let t = Process(); t.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
          t.arguments = ["-e", "on run argv", "-e", script, "-e", "end run", Weather.shared.statusLine]
          try? t.run()
        } else { Weather.shared.refresh() }
      case "osd":   // osd <icon: volume|brightness|keyboard|mic|0xGLYPH> <percent>  (like `omarchy osd -i … -p …`)
        if p.count > 2, let pct = Int(p[2]) {
          let named: [String: UInt32] = ["brightness": 0xF0379, "display": 0xF0379, "keyboard": 0xF030C,
                                         "mic": 0xF036C, "microphone": 0xF036C, "muted": 0xEEE8]
          let icon = p[1] == "volume" ? OSD.volumeIcon(pct) : (named[p[1]] ?? UInt32(p[1].replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 0xF028)
          OSD.shared.show(icon: icon, percent: pct)
        }
      case "speedtest": PanelController.shared.close(); SpeedTest.shared.show()
      case "wifi-qr": PanelController.shared.close(); WifiQR.shared.show(demo: p.count > 1 && p[1] == "demo")
      case "btpower": Bluetooth.setPower(!Bluetooth.powerOn); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { pushBluetooth() }
      default: break
      }
    }
  }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
