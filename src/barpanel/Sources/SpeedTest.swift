import AppKit
import SwiftUI

// Omarchy's internet speed test (shell/plugins/panels/speedtest + shell/Ui/SpeedTestOverlay.qml):
// two floating 270° dials on a dark scrim, download then upload, live readings, "Run again".
// Omarchy measures against its own server with a packaged client; here the transfers are native
// (URLSession, parallel streams) against Cloudflare's public speed endpoints.

final class SpeedTest: NSObject, ObservableObject, URLSessionDataDelegate {
  static let shared = SpeedTest()

  @Published var title = ""
  @Published var phase = ""            // "down" | "up" | ""
  @Published var running = false
  @Published var down: Double = 0      // Mbps
  @Published var up: Double = 0
  @Published var shownDown: Double = 0 // what the needles show (ignition sweep, then the readings)
  @Published var shownUp: Double = 0
  @Published var igniting = false
  @Published var fullScale: Double = 100
  @Published var error: String?

  static let scaleStops: [Double] = [100, 250, 500, 1000, 2500, 5000, 10000]
  private let warmup = 1.0, window = 5.0, streams = 6
  private var session: URLSession?
  private var window_: NSWindow?
  private var tick: Timer?
  private var started = Date(), measureFrom: Date?, lastByte = Date()
  private var bytes: Int64 = 0, measuredBytes: Int64 = 0
  private var sent: [Int: Int64] = [:]
  private let lock = NSLock()
  private var run = 0

  func show() {
    title = WiFi.iface?.ssid() ?? (WiFi.ip != nil ? "Wi-Fi" : "Network")
    present()
    start()
  }

  func dismiss() {
    stop()
    phase = ""; running = false
    window_?.orderOut(nil); window_ = nil
  }

  func start() {
    stop()
    run += 1
    error = nil; down = 0; up = 0; fullScale = Self.scaleStops[0]; running = true
    ignite()
    begin("down")
  }

  // Car-cluster power-on: both needles sweep to full scale and fall back.
  private func ignite() {
    let r = run
    igniting = true
    withAnimation(.easeInOut(duration: 0.55)) { shownDown = fullScale; shownUp = fullScale }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
      guard r == self.run else { return }
      withAnimation(.easeOut(duration: 0.65)) { self.shownDown = 0; self.shownUp = 0 }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
        guard r == self.run else { return }
        self.igniting = false
        withAnimation(.easeOut(duration: 0.6)) { self.shownDown = self.down; self.shownUp = self.up }
      }
    }
  }

  private func begin(_ p: String) {
    phase = p
    lock.lock(); bytes = 0; measuredBytes = 0; sent = [:]; lock.unlock()
    started = Date(); measureFrom = nil; lastByte = Date()
    let cfg = URLSessionConfiguration.ephemeral
    cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
    cfg.httpMaximumConnectionsPerHost = streams
    cfg.timeoutIntervalForRequest = 15
    session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    for _ in 0 ..< streams { launchTask() }
    tick?.invalidate()
    tick = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.sample() }
  }

  private func launchTask() {
    guard let session else { return }
    if phase == "down" {
      var req = URLRequest(url: URL(string: "https://speed.cloudflare.com/__down?bytes=25000000")!)
      req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
      session.dataTask(with: req).resume()
    } else {
      var req = URLRequest(url: URL(string: "https://speed.cloudflare.com/__up")!)
      req.httpMethod = "POST"
      req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
      session.uploadTask(with: req, from: Self.payload).resume()
    }
  }

  static let payload = Data(count: 25_000_000)

  private func stop() {
    tick?.invalidate(); tick = nil
    session?.invalidateAndCancel(); session = nil
  }

  private func sample() {
    let now = Date()
    let elapsed = now.timeIntervalSince(started)
    lock.lock(); let total = bytes; lock.unlock()

    if measureFrom == nil && elapsed >= warmup { measureFrom = now; lock.lock(); measuredBytes = bytes; lock.unlock() }
    var mbps: Double = 0
    if let from = measureFrom {
      let dt = now.timeIntervalSince(from)
      lock.lock(); let b = bytes - measuredBytes; lock.unlock()
      if dt > 0.2 { mbps = Double(b) * 8 / dt / 1_000_000 }
    } else if elapsed > 0.2 {
      mbps = Double(total) * 8 / elapsed / 1_000_000
    }
    if mbps > 0 { set(mbps) }

    if now.timeIntervalSince(lastByte) > 8 {
      fail(total == 0 ? "Couldn't reach the speed test server" : "The speed test stalled")
      return
    }
    if elapsed >= warmup + window { finishPhase() }
  }

  private func set(_ v: Double) {
    if phase == "down" { down = v } else { up = v }
    for s in Self.scaleStops where v <= s * 0.92 {
      if s > fullScale { withAnimation(.easeOut(duration: 0.4)) { fullScale = s } }
      break
    }
    if v > Self.scaleStops.last! * 0.92 { fullScale = Self.scaleStops.last! }
    guard !igniting else { return }
    withAnimation(.easeOut(duration: 0.6)) { if phase == "down" { shownDown = v } else { shownUp = v } }
  }

  private func finishPhase() {
    stop()
    if phase == "down" { begin("up") } else { phase = ""; running = false }
  }

  private func fail(_ msg: String) {
    stop()
    error = msg; phase = ""; running = false
  }

  // MARK: URLSession

  func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                  completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
    let code = (response as? HTTPURLResponse)?.statusCode ?? 200
    guard (200 ..< 300).contains(code) else {
      completionHandler(.cancel)
      DispatchQueue.main.async { if s === self.session { self.fail("The speed test server refused the test (HTTP \(code))") } }
      return
    }
    completionHandler(.allow)
  }

  func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    lock.lock(); bytes += Int64(data.count); lock.unlock()
    DispatchQueue.main.async { self.lastByte = Date() }
  }

  func urlSession(_ s: URLSession, task: URLSessionTask, didSendBodyData sent_: Int64,
                  totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
    lock.lock(); bytes += sent_; lock.unlock()
    DispatchQueue.main.async { self.lastByte = Date() }
  }

  func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError err: Error?) {
    // keep every stream busy until the window closes
    DispatchQueue.main.async {
      guard s === self.session, self.running else { return }
      if let e = err as? URLError, e.code == .cancelled { return }
      self.launchTask()
    }
  }

  // MARK: window

  private func present() {
    if window_ != nil { return }
    let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
    guard let s = screen else { return }
    let w = KeyOverlay(contentRect: s.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.level = .popUpMenu
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    w.isReleasedWhenClosed = false
    w.onEscape = { [weak self] in self?.dismiss() }
    w.onReturn = { [weak self] in if self?.running == false { self?.start() } }
    w.contentView = NSHostingView(rootView: SpeedTestOverlay(m: self))
    w.setFrame(s.frame, display: true)
    NSApp.activate(ignoringOtherApps: true)
    w.makeKeyAndOrderFront(nil)
    window_ = w
  }
}

struct SpeedTestOverlay: View {
  @ObservedObject var m: SpeedTest
  let dimWhite = Color.white.opacity(0.55)
  var body: some View {
    ZStack {
      Color.black.opacity(0.78).contentShape(Rectangle()).onTapGesture { m.dismiss() }
      VStack(spacing: 16) {
        if !m.title.isEmpty {
          Text(m.title.uppercased()).font(T.font(10, .bold)).tracking(2).foregroundStyle(dimWhite).lineLimit(1)
        }
        HStack(spacing: 48) {
          SpeedDial(label: "Download", value: m.down, shown: m.shownDown, fullScale: m.fullScale,
                    live: m.running && m.phase == "down", reading: m.igniting ? m.down : m.shownDown)
          SpeedDial(label: "Upload", value: m.up, shown: m.shownUp, fullScale: m.fullScale,
                    live: m.running && m.phase == "up", reading: m.igniting ? m.up : m.shownUp)
        }
        RunAgainButton { m.start() }
          .opacity(m.running ? 0 : 1).allowsHitTesting(!m.running)
          .animation(.easeOut(duration: 0.24), value: m.running)
          .help("Measure again")
        if let e = m.error {
          Text(e).font(T.font(11)).foregroundStyle(Color(red: 1, green: 0.42, blue: 0.42))
            .multilineTextAlignment(.center).frame(maxWidth: 440)
        }
      }
      .contentShape(Rectangle()).onTapGesture {}
    }
    .ignoresSafeArea()
  }
}

struct RunAgainButton: View {
  let action: () -> Void
  @Local private var hover = false
  var body: some View {
    Text("Run again").font(T.font(11)).foregroundStyle(.white)
      .padding(.horizontal, 14).padding(.vertical, 4)
      .background(Rectangle().fill(Color.white.opacity(hover ? 0.08 : 0.04)))
      .overlay(Rectangle().strokeBorder(Color.white.opacity(hover ? 0.6 : 0.4), lineWidth: 1))
      .contentShape(Rectangle())
      .onHover { hover = $0 }
      .onTapGesture(perform: action)
  }
}

/// Open arc from `start` sweeping clockwise; animatable so the value arc glides with the needle.
struct DialArc: Shape {
  var start: Double
  var sweep: Double
  var inset: CGFloat
  var animatableData: Double { get { sweep } set { sweep = newValue } }
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: r.width / 2 - inset,
             startAngle: .degrees(start), endAngle: .degrees(start + sweep), clockwise: false)
    return p
  }
}

struct SpeedDial: View {
  let label: String
  let value: Double
  let shown: Double
  let fullScale: Double
  let live: Bool
  let reading: Double
  let diameter: CGFloat = 210, arcWidth: CGFloat = 4
  let dialStart = 135.0, dialSweep = 270.0, tickCount = 46

  var body: some View {
    let fraction = fullScale > 0 ? max(0, min(1, shown / fullScale)) : 0
    let arcVisible = fraction > 0.004
    let engaged = live || value > 0
    ZStack {
      DialArc(start: dialStart, sweep: dialSweep, inset: arcWidth)
        .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: arcWidth, lineCap: .round))
      DialArc(start: dialStart, sweep: dialSweep * fraction, inset: arcWidth)
        .stroke(arcVisible ? T.accent.opacity(0.18) : .clear, style: StrokeStyle(lineWidth: arcWidth * 3, lineCap: .round))
      DialArc(start: dialStart, sweep: dialSweep * fraction, inset: arcWidth)
        .stroke(arcVisible ? T.accent : .clear, style: StrokeStyle(lineWidth: arcWidth, lineCap: .round))

      ForEach(0 ..< tickCount, id: \.self) { i in
        let major = i % 5 == 0
        VStack(spacing: 0) {
          Capsule().fill(Color.white.opacity(major ? 0.3 : 0.12))
            .frame(width: major ? 2 : 1, height: major ? 10 : 6)
            .padding(.top, arcWidth * 2 + (major ? 0 : 2))
          Spacer(minLength: 0)
        }
        .frame(width: diameter, height: diameter)
        .rotationEffect(.degrees(dialStart + Double(i) / Double(tickCount - 1) * dialSweep - 270))
      }

      // hubless needle, fading toward the pivot
      VStack(spacing: 0) {
        Capsule()
          .fill(LinearGradient(stops: [.init(color: T.accent, location: 0), .init(color: T.accent, location: 0.55),
                                       .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
          .frame(width: 3, height: diameter * 0.32)
          .padding(.top, arcWidth * 2 + 10)
        Spacer(minLength: 0)
      }
      .frame(width: diameter, height: diameter)
      .rotationEffect(.degrees(dialStart + fraction * dialSweep - 270))

      VStack(spacing: 0) {
        Text(reading < 10 ? String(format: "%.1f", reading) : String(format: "%.0f", reading))
          .font(T.font(24, .bold)).foregroundStyle(.white).monospacedDigit()
        Text("Mbps").font(T.font(10)).foregroundStyle(Color.white.opacity(0.55))
      }
      .offset(y: 14 + 18)

      VStack {
        Spacer()
        Text(label.uppercased()).font(T.font(10, .bold)).tracking(1.5).foregroundStyle(Color.white.opacity(0.55))
      }
    }
    .frame(width: diameter, height: diameter)
    .opacity(engaged ? 1 : 0.5)
    .animation(.easeOut(duration: 0.24), value: engaged)
  }
}
