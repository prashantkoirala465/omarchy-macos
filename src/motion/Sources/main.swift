// Motion: Hyprland-style window animations on macOS, without touching SIP (prototype).
//
// macOS lets only the WindowServer draw windows, and a window manager (Rift) can only resize them
// through Accessibility, so the app redraws on every frame of an animation and it flickers. Motion
// keeps Rift snapping instantly (`animate = false`) and covers each change with pictures instead:
//
//   1. When ⌘ goes down (⌘N, ⌘W, ⌘Q…), it screenshots the display: the "before" picture.
//   2. The moment N, W or Q goes down with ⌘ held, it covers the display with that picture (apps take
//      longer than that to open or close a window), so the new window's first frame and Rift's snap
//      happen underneath. If nothing changes within half a second, the cover goes away.
//   3. Once the windows have settled, it screenshots the windows in their new places and the bare
//      desktop, and animates the pictures from the old layout to the new one with Core Animation
//      (GPU-composited, so as smooth as the display): Omarchy's timings from default/hypr/looknfeel.lua.
//   4. Then it removes the cover; the real windows are already where the pictures ended.
//
// Needs Screen Recording (the pictures) and Input Monitoring (to see ⌘N/⌘W/⌘Q through a listen-only
// event tap). Idle cost: one modifier-flag read per tick, no captures.

import AppKit
import QuartzCore
import ScreenCaptureKit

let debug = ProcessInfo.processInfo.environment["MOTION_DEBUG"] != nil
func log(_ s: @autoclosure () -> String) { if debug { FileHandle.standardError.write((s() + "\n").data(using: .utf8)!) } }

// MARK: - Omarchy's curves and timings (Hyprland speed is in tenths of a second)

enum Curve {
  static let easeOutQuint = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
  static let almostLinear = CAMediaTimingFunction(controlPoints: 0.5, 0.5, 0.75, 1)
  static let linear = CAMediaTimingFunction(name: .linear)
}
enum Timing {
  static let windows = 0.303      // windows   3.03 easeOutQuint
  static let windowsIn = 0.328    // windowsIn 3.28 easeOutQuint, popin 87%
  static let windowsOut = 0.119   // windowsOut 1.19 linear, popin 87%
  static let fadeIn = 0.138       // fadeIn 1.38 almostLinear
  static let fadeOut = 0.117      // fadeOut 1.17 almostLinear
  static let popin: CGFloat = 0.87
}

// MARK: - Windows

struct Win { let id: CGWindowID; let frame: CGRect }   // frame: global, top-left origin, points

/// Ordinary app windows mostly on `display`, front to back. JankyBorders' frames are layer-0 windows
/// too; they're left out (the animation draws its own borders).
func windows(on display: CGRect) -> [Win] {
  guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
  else { return [] }
  let me = getpid()
  return list.compactMap { w in
    guard (w[kCGWindowLayer as String] as? Int) == 0,
          (w[kCGWindowOwnerPID as String] as? pid_t) != me,
          (w[kCGWindowOwnerName as String] as? String) != "borders",
          ((w[kCGWindowAlpha as String] as? Double) ?? 1) > 0.01,
          let b = w[kCGWindowBounds as String] as! CFDictionary?,
          let r = CGRect(dictionaryRepresentation: b), r.width >= 80, r.height >= 80 else { return nil }
    let i = r.intersection(display)
    guard !i.isNull, i.width * i.height >= 0.5 * r.width * r.height else { return nil }
    return Win(id: w[kCGWindowNumber as String] as! CGWindowID, frame: r)
  }
}

// MARK: - Borders (the same colors JankyBorders draws, from ~/.config/borders/bordersrc)

struct Borders {
  var active = CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
  var inactive = CGColor(red: 0.35, green: 0.35, blue: 0.35, alpha: 0.67)
  var width: CGFloat = 2

  static func load() -> Borders {
    var b = Borders()
    let p = (NSHomeDirectory() as NSString).appendingPathComponent(".config/borders/bordersrc")
    guard let s = try? String(contentsOfFile: p, encoding: .utf8) else { return b }
    func first(_ key: String) -> CGColor? {
      guard let line = s.split(separator: "\n").first(where: { $0.contains(key + "=") }),
            let m = line.range(of: "0x[0-9a-fA-F]{8}", options: .regularExpression),
            let v = UInt32(line[m].dropFirst(2), radix: 16) else { return nil }
      return CGColor(red: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                     blue: CGFloat(v & 0xff) / 255, alpha: CGFloat(v >> 24) / 255)
    }
    if let c = first("active_color") { b.active = c }
    if let c = first("inactive_color") { b.inactive = c }
    if let line = s.split(separator: "\n").first(where: { $0.contains("width=") }),
       let m = line.range(of: "[0-9.]+", options: .regularExpression), let w = Double(line[m]) {
      b.width = max(1, CGFloat(w) / 2)   // bordersrc width is in pixels at hidpi
    }
    return b
  }
}

// MARK: - Capture

struct Snap {
  let display: CGDirectDisplayID
  let bounds: CGRect      // global, points
  let image: CGImage
  let wins: [Win]
  var scale: CGFloat { CGFloat(image.width) / bounds.width }

  /// The color of one pixel (global point), e.g. a window's border or background.
  func color(at p: CGPoint) -> CGColor? {
    guard let px = crop(CGRect(x: p.x, y: p.y, width: 1 / scale, height: 1 / scale)) else { return nil }
    var v = [UInt8](repeating: 0, count: 4)
    guard let ctx = CGContext(data: &v, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.draw(px, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return CGColor(red: CGFloat(v[0]) / 255, green: CGFloat(v[1]) / 255, blue: CGFloat(v[2]) / 255, alpha: 1)
  }

  func crop(_ r: CGRect) -> CGImage? {
    let s = scale
    let px = CGRect(x: (r.minX - bounds.minX) * s, y: (r.minY - bounds.minY) * s, width: r.width * s, height: r.height * s)
      .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height)).integral
    return px.isNull ? nil : image.cropping(to: px)
  }
}

func screenshot(_ filter: SCContentFilter) async -> CGImage? {
  let cfg = SCStreamConfiguration()
  cfg.width = Int(filter.contentRect.width * CGFloat(filter.pointPixelScale))
  cfg.height = Int(filter.contentRect.height * CGFloat(filter.pointPixelScale))
  cfg.showsCursor = false
  cfg.captureResolution = .best
  return await withCheckedContinuation { k in
    SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg) { img, err in
      if let err { log("capture failed: \(err.localizedDescription)") }
      k.resume(returning: img)
    }
  }
}

// MARK: - Motion

@MainActor
final class Motion {
  private var content: SCShareableContent?
  private var full: [CGDirectDisplayID: SCContentFilter] = [:]     // display minus Motion's own windows
  private var overlays: [CGDirectDisplayID: (NSWindow, CALayer)] = [:]
  private var before: Snap?
  private var desktop: [CGDirectDisplayID: CGImage] = [:]   // the display without any windows
  private var capturing = false
  private var busy = false
  private var cmdDown = false
  private var armedUntil = Date.distantPast
  private var coveredAt: Date?
  private var coverWhenReady = false   // N/W/Q went down while the before picture was still being taken
  private var chain = false            // N/W/Q went down during an animation: keep covering, animate the next one
  private var timer: Timer?

  func start() {
    if !CGPreflightScreenCaptureAccess() { CGRequestScreenCaptureAccess() }
    startTap()
    Task { await refresh() }
    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
      Task { @MainActor in self?.overlays.values.forEach { $0.0.orderOut(nil) }; self?.overlays = [:]; await self?.refresh() }
    }
    // 120 Hz: reading the modifier flags costs nothing, and the window list is only read while armed.
    timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 120, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
  }

  private func refresh() async {
    // overlays first, so the filters below can leave them out
    for s in NSScreen.screens { if let d = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID { _ = overlay(d) } }
    try? await Task.sleep(nanoseconds: 100_000_000)
    guard let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) else {
      FileHandle.standardError.write("motion: no Screen Recording permission yet\n".data(using: .utf8)!); return
    }
    content = c
    if !CGPreflightScreenCaptureAccess() {
      FileHandle.standardError.write("motion: no Screen Recording permission; screenshots would be blank, so Motion stays idle\n".data(using: .utf8)!)
      return
    }
    let mine = c.windows.filter { $0.owningApplication?.processID == getpid() }
    full = Dictionary(uniqueKeysWithValues: c.displays.map {
      ($0.displayID, SCContentFilter(display: $0, excludingWindows: mine))
    })
    log("displays: \(full.keys.sorted()), own windows left out: \(mine.count)")
    // A content filter's first capture is slow; take a throwaway one now so the first ⌘N isn't late.
    for (did, f) in full { _ = await screenshot(f); await captureDesktop(did) }
  }

  private func displayUnderMouse() -> CGDirectDisplayID? {
    let p = NSEvent.mouseLocation
    let s = NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) } ?? NSScreen.main
    return s?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
  }

  /// ⌘N / ⌘W / ⌘Q went down (from the key event tap): cover now, before the app draws anything.
  func shortcut() {
    log("shortcut: busy \(busy) capturing \(capturing) before \(before != nil)")
    armedUntil = Date().addingTimeInterval(1.2)
    if busy { chain = true }
    else if capturing { coverWhenReady = true }
    else if let b = before, coveredAt == nil { cover(b) }
  }

  /// A listen-only tap for key-down events (it can't block or change them). macOS only delivers other
  /// apps' keys with Input Monitoring permission.
  private var tap: CFMachPort?
  private func startTap() {
    if !CGPreflightListenEventAccess() {
      CGRequestListenEventAccess()
      FileHandle.standardError.write("motion: no Input Monitoring permission yet; ⌘N/⌘W/⌘Q can't be seen\n".data(using: .utf8)!)
    }
    let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
    let me = Unmanaged.passUnretained(self).toOpaque()
    tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                            eventsOfInterest: mask, callback: { _, type, event, refcon in
      let m = Unmanaged<Motion>.fromOpaque(refcon!).takeUnretainedValue()
      if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let t = MainActor.assumeIsolated({ m.tap }) { CGEvent.tapEnable(tap: t, enable: true) }
      } else if type == .keyDown, event.flags.contains(.maskCommand),
                event.getIntegerValueField(.keyboardEventAutorepeat) == 0,
                [45, 13, 12].contains(event.getIntegerValueField(.keyboardEventKeycode)) {
        MainActor.assumeIsolated { m.shortcut() }
      }
      return Unmanaged.passUnretained(event)
    }, userInfo: me)
    guard let tap else { log("no event tap (Input Monitoring not granted)"); return }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
  }

  private func tick() {
    let cmd = CGEventSource.flagsState(.combinedSessionState).contains(.maskCommand)
    if cmd && !cmdDown { capture() }
    cmdDown = cmd
    if cmd { armedUntil = Date().addingTimeInterval(1.2) }
    if !cmd, !busy, coveredAt == nil, before != nil, Date() >= armedUntil { uncover() }   // drop the preloaded picture

    guard !busy, !capturing, Date() < armedUntil || coveredAt != nil, let b = before else { return }
    let now = windows(on: b.bounds)
    let old = Set(b.wins.map(\.id)), new = Set(now.map(\.id))
    guard old != new else {
      if let t = coveredAt, Date().timeIntervalSince(t) > 0.5 { uncover() }   // the shortcut did nothing
      return
    }
    // Missed the moment (no cover in time), or something big (a workspace switch, an app quitting with
    // many windows): let it snap as usual rather than replay it, and get a fresh picture.
    guard coveredAt != nil, old.symmetricDifference(new).count <= 2 else { uncover(); return }
    busy = true
    Task { await animate(from: b) }
  }

  /// The "before" picture, taken when ⌘ goes down (a shortcut that opens or closes a window follows).
  private func capture() {
    guard !busy, !capturing, let did = displayUnderMouse() else { return }
    guard let f = full[did] else { Task { await refresh() }; return }
    let bounds = CGDisplayBounds(did)
    let wins = windows(on: bounds)
    capturing = true
    let t = Date()
    Task {
      let img = await screenshot(f)
      capturing = false
      if let img {
        before = Snap(display: did, bounds: bounds, image: img, wins: wins)
        preload(before!)
        // N came while the picture was being taken: cover now if the window hasn't shown up yet
        if coverWhenReady, Set(windows(on: bounds).map(\.id)) == Set(wins.map(\.id)) { cover(before!) }
      }
      coverWhenReady = false
      log("before: \(wins.count) windows, \(Int(Date().timeIntervalSince(t) * 1000)) ms")
      await captureDesktop(did)
    }
  }

  /// The wallpaper and bar without windows, behind the animated ones. Taken after the before picture,
  /// off the critical path; a new content filter's first capture is slow.
  private func captureDesktop(_ did: CGDirectDisplayID) async {
    guard let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
          let d = c.displays.first(where: { $0.displayID == did }) else { return }
    let hide = c.windows.filter { $0.windowLayer == 0 || $0.owningApplication?.processID == getpid() }
    if let img = await screenshot(SCContentFilter(display: d, excludingWindows: hide)) { desktop[did] = img }
  }

  private func overlay(_ did: CGDirectDisplayID) -> (NSWindow, CALayer)? {
    if let o = overlays[did] { return o }
    guard let screen = NSScreen.screens.first(where: {
      ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) == did
    }) else { return nil }
    let w = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.hasShadow = false
    w.ignoresMouseEvents = true
    w.level = NSWindow.Level(rawValue: 20)   // above windows and their borders, under SketchyBar (25)
    w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    w.animationBehavior = .none
    let v = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
    v.wantsLayer = true
    w.contentView = v
    let root = CALayer()
    root.frame = v.bounds
    root.contentsScale = screen.backingScaleFactor
    v.layer!.addSublayer(root)
    w.setFrame(screen.frame, display: false)
    w.orderFrontRegardless()                // stays up, empty and click-through, so covering is instant
    overlays[did] = (w, root)
    return (w, root)
  }

  /// The curtain: the before picture, kept in the overlay at alpha 1/255 so it's already on the GPU and
  /// showing it is a single property change.
  private func curtain(_ did: CGDirectDisplayID) -> CALayer? {
    guard let (_, root) = overlay(did) else { return nil }
    if let c = root.sublayers?.first(where: { $0.name == "curtain" }) { return c }
    let c = CALayer()
    c.name = "curtain"
    c.frame = root.bounds
    root.addSublayer(c)
    return c
  }

  private func preload(_ b: Snap) {
    guard let c = curtain(b.display) else { return }
    CATransaction.begin(); CATransaction.setDisableActions(true)
    c.contents = b.image; c.contentsScale = b.scale; c.opacity = 1.0 / 255
    CATransaction.commit()
  }

  private func cover(_ b: Snap) {
    guard let c = curtain(b.display) else { return }
    CATransaction.begin(); CATransaction.setDisableActions(true)
    c.opacity = 1
    CATransaction.commit(); CATransaction.flush()
    coveredAt = Date()
    log("covered")
  }

  private func uncover() {
    coveredAt = nil
    chain = false
    before = nil
    for (_, root) in overlays.values { clear(root) }
    log("uncovered")
    if cmdDown { capture() }   // still holding ⌘: be ready for the next shortcut
  }

  /// Display-local layer rect (bottom-left origin) for a global top-left rect.
  private func local(_ r: CGRect, _ display: CGRect) -> CGRect {
    CGRect(x: r.minX - display.minX, y: display.height - (r.minY - display.minY) - r.height, width: r.width, height: r.height)
  }

  private func animate(from b: Snap) async {
    var next: Snap?   // set when another ⌘N/W/Q came during this animation
    defer {
      busy = false
      if let n = next { before = n; preload(n); cover(n) } else { uncover() }
    }
    guard let (_, root) = overlay(b.display), let curtain = curtain(b.display) else { return }
    let t0 = Date()
    // 1. The display is already covered with the before picture (by the shortcut, or the last animation).

    // 2. Wait for Rift to tile: some window has moved since the change (a new window first shows at
    //    its own size, a closed one leaves the others where they were), no two windows overlap, and
    //    nothing has moved for 3 polls. Then a little longer for the apps to draw at their new size.
    var last = Dictionary(b.wins.map { ($0.id, $0.frame) }, uniquingKeysWith: { a, _ in a })
    var first = true, moved = false, stable = 0
    while Date().timeIntervalSince(t0) < 0.7 {
      try? await Task.sleep(nanoseconds: 16_000_000)
      let ws = windows(on: b.bounds)
      let cur = Dictionary(ws.map { ($0.id, $0.frame) }, uniquingKeysWith: { a, _ in a })
      if cur == last { stable += 1 } else {
        stable = 0
        // the first poll only sees the window appear or vanish; any change after that is Rift tiling
        let common = Set(cur.keys).intersection(last.keys)
        if !first || common.contains(where: { cur[$0] != last[$0] }) { moved = true }
      }
      log(String(format: "%4.0f ms ", Date().timeIntervalSince(t0) * 1000) + ws.map { "\($0.id):\(Int($0.frame.minX)),\(Int($0.frame.minY)) \(Int($0.frame.width))x\(Int($0.frame.height))" }.joined(separator: "  "))
      first = false
      last = cur
      let overlap = ws.indices.contains { i in ws.indices.contains { j in
        j > i && { let r = ws[i].frame.intersection(ws[j].frame); return !r.isNull && r.width * r.height > 16 }() } }
      if stable >= 3 && !overlap && (moved || Date().timeIntervalSince(t0) > 0.3) { break }
    }
    try? await Task.sleep(nanoseconds: 30_000_000)
    let settled = Date().timeIntervalSince(t0)

    // 3. The windows in their new places, and the desktop without any windows.
    let after = windows(on: b.bounds)
    if desktop[b.display] == nil { await captureDesktop(b.display) }
    guard let f = full[b.display], let imgA = await screenshot(f), let imgB = desktop[b.display] else { clear(root); return }
    let a = Snap(display: b.display, bounds: b.bounds, image: imgA, wins: after)
    if let dir = ProcessInfo.processInfo.environment["MOTION_DUMP"] {
      for (n, i) in [("before", b.image), ("after", imgA), ("desktop", imgB)] {
        let rep = NSBitmapImageRep(cgImage: i)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(n).png"))
      }
    }
    log("settled \(Int(settled * 1000)) ms, captured \(Int(Date().timeIntervalSince(t0) * 1000)) ms")

    // 4. Animate. Every window keeps its real border (JankyBorders draws it just outside the frame, so
    //    the pictures are cropped that much wider). A window that changes size shows its new content
    //    at its real size, clipped by the moving frame, like a live resize, rather than stretched.
    let style = Borders.load()
    let oldFrames = Dictionary(b.wins.map { ($0.id, $0.frame) }, uniquingKeysWith: { x, _ in x })
    let newIDs = Set(after.map(\.id))
    CATransaction.begin(); CATransaction.setDisableActions(true)
    curtain.removeFromSuperlayer()
    let bg = CALayer()
    bg.frame = root.bounds; bg.contents = imgB; bg.contentsScale = a.scale
    root.addSublayer(bg)

    let bw = style.width
    /// A window exactly as it is on screen, border included.
    func card(_ snap: Snap, _ frame: CGRect) -> CALayer {
      let l = CALayer()
      let r = frame.insetBy(dx: -bw, dy: -bw)
      l.frame = local(r, b.bounds)
      l.contents = snap.crop(r)
      l.contentsScale = snap.scale
      l.contentsGravity = .resize
      return l
    }
    func anim(_ key: String, from: Any?, to: Any?, _ dur: Double, _ fn: CAMediaTimingFunction) -> CABasicAnimation {
      let x = CABasicAnimation(keyPath: key)
      x.fromValue = from; x.toValue = to; x.duration = dur; x.timingFunction = fn
      return x
    }

    func move(_ l: CALayer, from o: CGRect) {
      l.add(anim("position", from: NSValue(point: CGPoint(x: o.midX, y: o.midY)), to: NSValue(point: CGPoint(x: l.frame.midX, y: l.frame.midY)),
                 Timing.windows, Curve.easeOutQuint), forKey: "p")
      l.add(anim("bounds.size", from: NSValue(size: o.size), to: NSValue(size: l.bounds.size), Timing.windows, Curve.easeOutQuint), forKey: "s")
    }

    // back to front, so the front window ends up on top
    for w in after.reversed() {
      guard let old = oldFrames[w.id] else {   // opened: popin 87% + fade in
        let l = card(a, w.frame)
        root.addSublayer(l)
        l.add(anim("transform.scale", from: Timing.popin, to: 1, Timing.windowsIn, Curve.easeOutQuint), forKey: "in")
        l.add(anim("opacity", from: 0, to: 1, Timing.fadeIn, Curve.almostLinear), forKey: "fade")
        continue
      }
      guard old != w.frame else { root.addSublayer(card(a, w.frame)); continue }   // unchanged: pixel-identical
      // moved or resized: the border (its real color) and the content, clipped, animated together
      let border = CALayer()
      border.frame = local(w.frame.insetBy(dx: -bw, dy: -bw), b.bounds)
      border.borderWidth = bw
      border.borderColor = a.color(at: CGPoint(x: w.frame.midX, y: w.frame.minY - bw / 2)) ?? style.inactive
      border.cornerRadius = bw * 2
      let content = CALayer()
      content.frame = local(w.frame, b.bounds)
      content.contents = a.crop(w.frame)
      content.contentsScale = a.scale
      content.contentsGravity = .topLeft
      content.masksToBounds = true
      content.backgroundColor = a.color(at: CGPoint(x: w.frame.maxX - 4, y: w.frame.maxY - 4))
      root.addSublayer(border); root.addSublayer(content)
      move(border, from: local(old.insetBy(dx: -bw, dy: -bw), b.bounds))
      move(content, from: local(old, b.bounds))
    }
    for w in b.wins where !newIDs.contains(w.id) {   // closed: popin 87% out + fade out, on top
      let l = card(b, w.frame)
      l.opacity = 0
      root.addSublayer(l)
      l.add(anim("transform.scale", from: 1, to: Timing.popin, Timing.windowsOut, Curve.linear), forKey: "out")
      l.add(anim("opacity", from: 1, to: 0, Timing.fadeOut, Curve.almostLinear), forKey: "fade")
    }
    CATransaction.commit()

    try? await Task.sleep(nanoseconds: UInt64((max(Timing.windows, Timing.windowsIn) + 0.02) * 1e9))
    // Another shortcut came meanwhile: stay covered on the picture of this result (exactly how the
    // screen was before that change) and let the next animation start from it.
    if chain { chain = false; next = a }
    clear(root)
    log("done \(Int(Date().timeIntervalSince(t0) * 1000)) ms\(next != nil ? ", chaining" : "")")
  }

  private func clear(_ root: CALayer) {
    CATransaction.begin(); CATransaction.setDisableActions(true)
    root.sublayers?.forEach { $0.removeFromSuperlayer() }
    CATransaction.commit()
  }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let motion = MainActor.assumeIsolated { Motion() }
MainActor.assumeIsolated { motion.start() }
app.run()
