import AppKit
import Combine
import CoreAudio
import SwiftUI

// MARK: - Live levels
//
// Watches output volume, mute and display brightness however they change (keyboard keys, Control
// Center, other apps), so open panels follow them. The OSD is only for things macOS shows no HUD
// for (the keyboard backlight shortcut, scripts). Volume is event-driven
// (CoreAudio property listeners); macOS has no public brightness notification, so brightness is
// sampled twice a second (a DisplayServices read, microseconds).

final class Levels: ObservableObject {
  static let shared = Levels()
  @Published var volume = Audio.volume(input: false)
  @Published var muted = Audio.muted
  @Published var brightness = Display.brightness ?? 0.5

  private var device: AudioDeviceID = 0
  private var listeners: [(AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
  private var timer: Timer?
  private var pending = false

  func start() {
    var def = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                         mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &def, .main) { [weak self] _, _ in
      self?.bindDevice()
      self?.audioChanged(osd: false)   // switching outputs isn't a volume change
    }
    bindDevice()
    timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.sampleBrightness() }
  }

  private func bindDevice() {
    for (var a, block) in listeners { AudioObjectRemovePropertyListenerBlock(device, &a, .main, block) }
    listeners.removeAll()
    device = Audio.defaultDevice(input: false)
    let scope = kAudioDevicePropertyScopeOutput
    let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.coalesce() }
    var sels: [(AudioObjectPropertySelector, UInt32)] = [(kAudioDevicePropertyMute, kAudioObjectPropertyElementMain)]
    for el: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] { sels.append((kAudioDevicePropertyVolumeScalar, el)) }
    for (sel, el) in sels {
      var a = AudioObjectPropertyAddress(mSelector: sel, mScope: scope, mElement: el)
      guard AudioObjectHasProperty(device, &a) else { continue }
      if AudioObjectAddPropertyListenerBlock(device, &a, .main, block) == noErr { listeners.append((a, block)) }
    }
  }

  // Left and right channels fire separately: read once per burst.
  private func coalesce() {
    guard !pending else { return }
    pending = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { self.pending = false; self.audioChanged(osd: true) }
  }

  private func audioChanged(osd: Bool) {
    let v = Audio.volume(input: false), m = Audio.muted
    let changed = abs(v - volume) > 0.004 || m != muted
    volume = v; muted = m
    guard osd, changed else { return }
    bar(["--trigger", "volume_change"])
    // No OSD here: macOS shows its own volume HUD, which can't be turned off.
  }

  // Only while the display panel is open (it's the only thing that shows brightness). No OSD:
  // macOS shows its own brightness HUD.
  private func sampleBrightness() {
    guard PanelController.shared.current == "display",
          let b = Display.brightness, abs(b - brightness) > 0.004 else { return }
    brightness = b
  }
}

// MARK: - OSD (Omarchy's shell/plugins/osd)

final class OSD: ObservableObject {
  static let shared = OSD()
  @Published var icon: UInt32 = 0xF028
  @Published var percent = 0
  @Published var shown = false
  private var window: NSPanel?
  private var hide: DispatchWorkItem?

  static func volumeIcon(_ pct: Int) -> UInt32 { pct <= 0 ? 0xEEE8 : pct <= 33 ? 0xF026 : pct <= 66 ? 0xF027 : 0xF028 }

  /// Shows the card for 1.2 s (Omarchy's default duration); each new value restarts the timer.
  func show(icon: UInt32, percent: Int, duration: Double = 1.2) {
    self.icon = icon
    withAnimation(.easeOut(duration: 0.14)) { self.percent = max(0, min(100, percent)) }
    present()
    withAnimation(.easeOut(duration: 0.12)) { shown = true }
    hide?.cancel()
    let h = DispatchWorkItem { [weak self] in
      guard let self else { return }
      withAnimation(.easeIn(duration: 0.15)) { self.shown = false }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { if !self.shown { self.window?.orderOut(nil) } }
    }
    hide = h
    DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: h)
  }

  private func present() {
    let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
    guard let s = screen else { return }
    if window == nil {
      let w = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
      w.isOpaque = false
      w.backgroundColor = .clear
      w.hasShadow = false
      w.level = .popUpMenu
      w.ignoresMouseEvents = true
      w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
      w.contentView = NSHostingView(rootView: OSDCard(m: self))
      window = w
    }
    guard let w = window, let host = w.contentView else { return }
    let size = host.fittingSize
    // bottom centre, 67 px above the screen edge
    w.setFrame(NSRect(x: s.frame.midX - size.width / 2, y: s.frame.minY + px(67), width: size.width, height: size.height),
               display: true)
    w.orderFrontRegardless()
  }
}

struct OSDCard: View {
  @ObservedObject var m: OSD
  var body: some View {
    HStack(spacing: px(16)) {
      Glyph(m.icon, size: 28, color: T.fg).frame(width: px(34))   // fixed column: the bar keeps its place
      ZStack(alignment: .leading) {
        Rectangle().fill(T.fg.opacity(0.45))
        Rectangle().fill(T.accent).frame(width: px(142) * CGFloat(m.percent) / 100)
      }
      .frame(width: px(142), height: px(6))
      Text("\(m.percent)%")
        .font(T.font(14, .bold)).foregroundStyle(T.fg).monospacedDigit()
        .frame(width: px(44), alignment: .trailing)
    }
    .padding(px(16))
    .background(Rectangle().fill(T.bg.opacity(0.97)))
    .overlay(Rectangle().strokeBorder(T.accent, lineWidth: max(1, px(2))))
    .opacity(m.shown ? 1 : 0)
    .fixedSize()
  }
}
