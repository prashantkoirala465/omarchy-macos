import Combine
import SwiftUI
import AppKit
import CoreText

// Omarchy (quattro) panel primitives, from shell/Ui/*.qml.
// All sizes are Omarchy's px at base font 12, scaled by T.scale via px().

func px(_ v: CGFloat) -> CGFloat { v * T.scale }

extension T {
  /// Qt.darker(foreground, f)
  static func darker(_ f: Double) -> Color {
    let v = Palette.shared.hex("foreground", 0xCBE0F0)
    func c(_ s: UInt32) -> Double { Double((v >> s) & 0xff) / 255 / f }
    return Color(.sRGB, red: c(16), green: c(8), blue: c(0))
  }
  static var urgent: Color { red }
}

/// Hero row: 24px icon in a 28px slot, title 14 bold, meta caption 10 bold uppercased (tracking 1.2).
struct OHero<Trailing: View>: View {
  let icon: UInt32
  var iconColor: Color = T.fg
  var iconOpacity: Double = 1
  let title: String
  var meta: String = ""
  var rotating: [String]? = nil
  var metaColor: Color = T.dim
  var uppercase = true
  @ViewBuilder var trailing: Trailing
  var body: some View {
    HStack(spacing: 0) {
      Glyph(icon, size: 24, color: iconColor).opacity(iconOpacity)
        .frame(width: px(28), alignment: .leading)
      VStack(alignment: .leading, spacing: px(2)) {
        Text(title).font(T.font(14, .bold)).lineLimit(1).truncationMode(.tail)
        Group {
          if let r = rotating, !r.isEmpty { RotatingText(phrases: r.map { uppercase ? $0.uppercased() : $0 }) }
          else { Text(uppercase ? meta.uppercased() : meta) }
        }
        .font(T.font(10, .bold)).tracking(1.2).foregroundStyle(metaColor).lineLimit(1)
      }
      .padding(.leading, px(14))
      Spacer(minLength: px(12))
      trailing
    }
  }
}
extension OHero where Trailing == EmptyView {
  init(icon: UInt32, iconColor: Color = T.fg, iconOpacity: Double = 1, title: String, meta: String = "",
       rotating: [String]? = nil, metaColor: Color = T.dim, uppercase: Bool = true) {
    self.init(icon: icon, iconColor: iconColor, iconOpacity: iconOpacity, title: title, meta: meta,
              rotating: rotating, metaColor: metaColor, uppercase: uppercase) { EmptyView() }
  }
}

/// Phrase that changes every 2.8s (fade out 150ms, swap, fade in 200ms).
struct RotatingText: View {
  let phrases: [String]
  @Local private var i = 0
  @Local private var o = 1.0
  private let tick = Timer.publish(every: 2.8, on: .main, in: .common).autoconnect()
  var body: some View {
    Text(phrases.isEmpty ? "" : phrases[i % phrases.count]).opacity(o)
      .onAppear { i = Int.random(in: 0 ..< max(1, phrases.count)) }
      .onReceive(tick) { _ in
        withAnimation(.easeOut(duration: 0.15)) { o = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
          i += 1
          withAnimation(.easeOut(duration: 0.2)) { o = 1 }
        }
      }
  }
}

/// PanelSectionHeader: caption 10 bold dim, with an optional value / control on the right.
struct OSection<Trailing: View>: View {
  let title: String
  @ViewBuilder var trailing: Trailing
  var body: some View {
    HStack(spacing: px(6)) {
      Text(title).font(T.font(10, .bold)).foregroundStyle(T.dim)
      Spacer(minLength: 0)
      trailing
    }
    .padding(.top, px(2))
  }
}
extension OSection where Trailing == EmptyView {
  init(_ title: String) { self.init(title: title) { EmptyView() } }
}
extension OSection where Trailing == Text {
  init(_ title: String, value: String, dimmed: Bool = false) {
    self.init(title: title) {
      Text(value).font(T.font(10, .bold)).foregroundStyle(T.dim.opacity(dimmed ? 0.5 : 1))
    }
  }
}

struct OSeparator: View {
  var body: some View { Rectangle().fill(T.fg.opacity(0.12)).frame(height: 1) }
}

/// ToggleSwitch: square 42×22 track, 16px knob inset 3 (mini: 23×12, knob 8, inset 2).
struct OToggle: View {
  let isOn: Bool
  var mini = false
  let action: (Bool) -> Void
  @Local private var hover = false
  var body: some View {
    let h = px(mini ? 12 : 22), w = px(mini ? 23 : 42), k = px(mini ? 8 : 16), inset = px(mini ? 2 : 3)
    let pad = px(mini ? 3 : 6)
    ZStack(alignment: isOn ? .trailing : .leading) {
      Rectangle().fill(T.fg.opacity(isOn ? 0.18 : 0.04))
        .overlay(Rectangle().strokeBorder(T.fg.opacity(isOn ? 0 : 0.4), lineWidth: 1))
        .frame(width: w, height: h)
      Rectangle().fill(isOn ? T.fg : T.darker(1.25)).frame(width: k, height: k).padding(inset)
    }
    .animation(.timingCurve(0.33, 1, 0.68, 1, duration: 0.12), value: isOn)
    .padding(pad)
    .overlay(Rectangle().strokeBorder(T.fg.opacity(hover ? 0.25 : 0), lineWidth: 1))
    .contentShape(Rectangle())
    .onHover { hover = $0 }
    .onTapGesture { action(!isOn) }
  }
}

/// PanelSlider: 4px track (fg α0.18) inset 7, fg fill, 14px fg knob with a 2px background ring.
/// Wrapped in Omarchy's 30px slider row with 6px side margins.
struct OSlider: View {
  @Binding var value: Double
  var range: ClosedRange<Double> = 0 ... 1
  var step: Double = 0.05
  var dimmed = false
  var onChange: (Double) -> Void
  @Local private var hover = false
  @Local private var dragging = false
  var body: some View {
    GeometryReader { geo in
      let knob = px(14), inset = knob / 2
      let w = max(1, geo.size.width - knob)
      let f = (min(range.upperBound, max(range.lowerBound, value)) - range.lowerBound) / (range.upperBound - range.lowerBound)
      ZStack(alignment: .leading) {
        Capsule().fill(T.fg.opacity(0.18)).frame(height: px(4)).padding(.horizontal, inset)
        Capsule().fill(T.fg).frame(width: max(0, w * f), height: px(4)).padding(.leading, inset)
        Circle().fill(T.fg).overlay(Circle().strokeBorder(T.bg, lineWidth: px(2)))
          .frame(width: knob, height: knob)
          .scaleEffect(hover || dragging ? 1.15 : 1)
          .offset(x: w * f)
      }
      .frame(height: px(22))
      .frame(maxHeight: .infinity)
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 0)
        .onChanged { g in
          dragging = true
          let v = range.lowerBound + Double(max(0, min(1, (g.location.x - inset) / w))) * (range.upperBound - range.lowerBound)
          value = v; onChange(v)
        }
        .onEnded { _ in dragging = false })
      .onHover { h in withAnimation(.easeOut(duration: 0.11)) { hover = h } }
    }
    .frame(height: px(30))
    .padding(.horizontal, px(6))
    .opacity(dimmed ? 0.5 : 1)
    .background(Rectangle().fill(T.fg.opacity(hover ? 0.08 : 0)))
    .overlay(Rectangle().strokeBorder(T.fg.opacity(hover ? 0.25 : 0), lineWidth: 1))
  }
}

/// CursorSurface row: hover = α0.08 fill + 1px α0.25 border; current = α0.18 fill, no border.
struct ORow<Content: View>: View {
  var current = false
  var vPad: CGFloat = 5
  var hPad: CGFloat = 6
  var action: (() -> Void)? = nil
  @ViewBuilder var content: Content
  @Local private var hover = false
  var body: some View {
    HStack(spacing: 0) { content }
      .padding(.horizontal, px(hPad)).padding(.vertical, px(vPad))
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Rectangle().fill(T.fg.opacity(hover ? 0.08 : (current ? 0.18 : 0))))
      .overlay(Rectangle().strokeBorder(T.fg.opacity(hover ? 0.25 : 0), lineWidth: 1))
      .animation(.linear(duration: 0.06), value: hover)
      .contentShape(Rectangle())
      .onHover { hover = $0 }
      .onTapGesture { action?() }
  }
}

/// Button / pill: bodySmall 11, padding 10×8, 1px fg α0.4 border; active = α0.18 fill; selected = bold.
struct OPill: View {
  var icon: UInt32? = nil
  let title: String
  var active = false
  var selected = false
  var font: CGFloat = 11
  var padX: CGFloat = 10
  var color: Color = T.fg
  let action: () -> Void
  @Local private var hover = false
  var body: some View {
    HStack(spacing: px(8)) {
      if let icon { Glyph(icon, size: 14, color: color) }
      Text(title).font(T.font(font, selected ? .bold : .regular)).foregroundStyle(color).lineLimit(1)
    }
    .padding(.horizontal, px(padX)).padding(.vertical, px(8))
    .frame(maxWidth: .infinity)
    .background(Rectangle().fill(color.opacity(hover ? 0.08 : (active ? 0.18 : 0.04))))
    // Omarchy's bordered Button: a chosen pill keeps its normal border (α0.4) on top of the
    // selected fill (α0.18); hover swaps in the hover-cursor border (α0.25).
    .overlay(Rectangle().strokeBorder(color.opacity(hover ? 0.25 : 0.4), lineWidth: 1))
    .contentShape(Rectangle())
    .onHover { hover = $0 }
    .onTapGesture(perform: action)
  }
}

/// PanelActionButton: transparent icon button, hover fill α0.08.
struct OIconButton: View {
  let icon: UInt32
  var size: CGFloat = 14
  var color: Color = T.fg
  var help: String? = nil
  let action: () -> Void
  @Local private var hover = false
  var body: some View {
    Glyph(icon, size: size, color: color)
      .frame(width: px(max(22, size + 8)) + 1, height: px(max(22, size + 8)) + 1)
      .background(Rectangle().fill(T.fg.opacity(hover ? 0.08 : 0)))
      .contentShape(Rectangle())
      .onHover { hover = $0 }
      .onTapGesture(perform: action)
      .help(help ?? "")
  }
}

/// Label/value stat pair (bodySmall 11: label fg α0.6, value fg right-aligned).
struct OStat: View {
  let label: String
  let value: String
  var valueColor: Color = T.fg
  var body: some View {
    HStack(spacing: px(6)) {
      Text(label).font(T.font(11)).foregroundStyle(T.fg.opacity(0.6)).lineLimit(1)
      Spacer(minLength: 0)
      Text(value).font(T.font(11)).foregroundStyle(valueColor).lineLimit(1)
    }
  }
}

/// A Nerd Font glyph drawn as a vector shape, so wide icons are never clipped to the
/// font's (narrower) character advance.
struct GlyphShape: Shape {
  let cp: UInt32
  func path(in rect: CGRect) -> Path {
    let font = CTFontCreateWithName(T.fontName as CFString, 1000, nil)
    var ch = Array(String(UnicodeScalar(cp).map(Character.init) ?? " ").utf16)
    var glyphs = [CGGlyph](repeating: 0, count: ch.count)
    guard CTFontGetGlyphsForCharacters(font, &ch, &glyphs, ch.count),
          let cg = CTFontCreatePathForGlyph(font, glyphs[0], nil) else { return Path() }
    let b = cg.boundingBox
    let s = min(rect.width / b.width, rect.height / b.height)
    var t = CGAffineTransform(translationX: rect.midX, y: rect.midY)
      .scaledBy(x: s, y: -s)
      .translatedBy(x: -b.midX, y: -b.midY)
    return Path(cg.copy(using: &t) ?? cg)
  }
}
