import SwiftUI
import CoreText
import AppKit

// MARK: - Theme (coolnight, Omarchy-style tokens)

/// Current theme palette (~/.local/state/theme/palette.json, written by `theme set`).
final class Palette {
  static let shared = Palette()
  private(set) var raw: [String: String] = [:]
  init() { reload() }
  func reload() {
    let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/theme/palette.json")
    if let d = try? Data(contentsOf: url), let j = try? JSONSerialization.jsonObject(with: d) as? [String: String] { raw = j }
  }
  func hex(_ key: String, _ fallback: UInt32) -> UInt32 {
    guard let s = raw[key]?.trimmingCharacters(in: CharacterSet(charactersIn: "#")), let v = UInt32(s.prefix(6), radix: 16) else { return fallback }
    return v
  }
  func color(_ key: String, _ fallback: UInt32) -> Color { Color(hex: hex(key, fallback)) }
  /// "0xffRRGGBB" for sketchybar
  func argb(_ key: String, _ fallback: UInt32, alpha: String = "ff") -> String { "0x\(alpha)" + String(format: "%06x", hex(key, fallback)) }
}

enum T {
  static var bg: Color { Palette.shared.color("background", 0x011423) }
  static var fg: Color { Palette.shared.color("foreground", 0xCBE0F0) }
  static var accent: Color { Palette.shared.color("accent", 0x0FC5ED) }
  static var border: Color { Palette.shared.color("selection", 0x214969) }
  static var red: Color { Palette.shared.color("red", 0xE52E2E) }
  static var green: Color { Palette.shared.color("green", 0x44FFB1) }
  static var yellow: Color { Palette.shared.color("yellow", 0xFFE073) }
  /// Omarchy's Qt.darker(foreground, 1.4)
  static var dim: Color {
    let v = Palette.shared.hex("foreground", 0xCBE0F0)
    func c(_ s: UInt32) -> Double { Double((v >> s) & 0xff) / 255 / 1.4 }
    return Color(.sRGB, red: c(16), green: c(8), blue: c(0))
  }
  static var faint: Color { fg.opacity(0.4) }
  static var line: Color { fg.opacity(0.4) }      // normal control border (alpha 0.4)
  static var track: Color { fg.opacity(0.18) }    // selected fill (alpha 0.18)

  static let fontName = "JetBrainsMono Nerd Font"
  /// Panel scale (Omarchy font base-size 14 instead of 12, like the bar).
  static let scale: CGFloat = 1.15
  static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    Font.custom(fontName, size: size * scale).weight(weight)
  }
  static let caption = font(10, .bold)
  static let body = font(12)
  static let title = font(14, .bold)
  static let display = font(24, .bold)

  static let panelPadding: CGFloat = 18 * 1.15
  static let rowHeight: CGFloat = 28 * 1.15
  static let radius: CGFloat = 0   // Omarchy: corners follow Hyprland rounding = 0
  static let hover = 0.08, selected = 0.18, pressed = 0.22
}

extension Color {
  init(hex: UInt32, alpha: Double = 1) {
    self.init(.sRGB,
              red: Double((hex >> 16) & 0xff) / 255,
              green: Double((hex >> 8) & 0xff) / 255,
              blue: Double(hex & 0xff) / 255,
              opacity: alpha)
  }
}

/// Nerd-font glyph from a codepoint.
func G(_ cp: UInt32) -> String { String(UnicodeScalar(cp).map(Character.init) ?? " ") }

struct Glyph: View {
  let cp: UInt32
  var size: CGFloat = 14
  var color: Color = T.fg
  init(_ cp: UInt32, size: CGFloat = 14, color: Color = T.fg) { self.cp = cp; self.size = size; self.color = color }
  // Nerd Font icons are often wider than the font's character cell, and SwiftUI's Text clips
  // them to it (the cut-off display/audio/wifi icons). Draw the glyph outline instead, at the
  // same point size, centred in a slot as tall as the text line.
  var body: some View {
    let pt = size * T.scale
    if GlyphOutline.exists(cp) {
      let w = max(pt * 1.25, GlyphOutline.width(cp, pt) + 2)
      GlyphOutline(cp: cp, pt: pt).fill(color).frame(width: w, height: pt * 1.32)
    } else {
      Text(G(cp)).font(Font.custom(T.fontName, size: pt)).foregroundStyle(color).frame(minWidth: pt * 1.25)
    }
  }
}

// MARK: - Panel chrome

struct PanelCard<Content: View>: View {
  let width: CGFloat
  var borderColor: Color = T.accent
  var spacing: CGFloat = 14
  var padding: CGFloat = 14
  @ViewBuilder var content: Content
  @Local private var shown = false
  var body: some View {
    VStack(alignment: .leading, spacing: spacing * T.scale) { content }
      .padding(padding * T.scale)
      .frame(width: width * T.scale, alignment: .leading)
      .background(Rectangle().fill(T.bg))
      .overlay(Rectangle().strokeBorder(borderColor, lineWidth: 2))
      .scaleEffect(shown ? 1 : 0.97, anchor: .top)
      .opacity(shown ? 1 : 0)
      .onAppear { withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.18)) { shown = true } }
      .foregroundStyle(T.fg)
      .font(T.body)
  }
}

/// Omarchy "hero": big icon, bold title, dim meta line, optional trailing control.
struct Hero<Trailing: View>: View {
  let icon: UInt32
  var iconColor: Color = T.fg
  let title: String
  var meta: String? = nil
  @ViewBuilder var trailing: Trailing
  var body: some View {
    HStack(spacing: 12) {
      Glyph(icon, size: 24, color: iconColor)
      VStack(alignment: .leading, spacing: 2) {
        Text(title).font(T.title).lineLimit(1)
        if let meta { Text(meta).font(T.caption).foregroundStyle(T.dim).lineLimit(1) }
      }
      Spacer(minLength: 8)
      trailing
    }
  }
}
extension Hero where Trailing == EmptyView {
  init(icon: UInt32, iconColor: Color = T.fg, title: String, meta: String? = nil) {
    self.init(icon: icon, iconColor: iconColor, title: title, meta: meta) { EmptyView() }
  }
}

struct SectionHeader: View {
  let text: String
  var trailing: String? = nil
  var body: some View {
    HStack {
      Text(text).font(T.caption).foregroundStyle(T.dim)
      Spacer()
      if let trailing { Text(trailing).font(T.caption).foregroundStyle(T.accent) }
    }
  }
}

struct Divider2: View {
  var body: some View { Rectangle().fill(T.fg.opacity(0.15)).frame(height: 1) }
}

struct ToggleSwitch: View {
  @Binding var isOn: Bool
  var onChange: ((Bool) -> Void)? = nil
  var body: some View {
    let h: CGFloat = 22, w = h * 1.9
    ZStack(alignment: isOn ? .trailing : .leading) {
      Rectangle().fill(isOn ? T.accent : T.fg.opacity(0.04)).frame(width: w, height: h)
        .overlay(Rectangle().strokeBorder(isOn ? T.accent : T.line, lineWidth: 1))
      Rectangle().fill(isOn ? T.bg : T.fg).frame(width: h - 8, height: h - 8).padding(4)
    }
    .contentShape(Rectangle())
    .onTapGesture {
      withAnimation(.easeOut(duration: 0.12)) { isOn.toggle() }
      onChange?(isOn)
    }
  }
}

struct PanelSlider: View {
  @Binding var value: Double   // 0...1
  var onChange: (Double) -> Void
  @Local private var hovering = false
  var body: some View {
    GeometryReader { geo in
      let w = geo.size.width
      let x = max(0, min(1, value)) * w
      ZStack(alignment: .leading) {
        Capsule().fill(T.track).frame(height: 4)
        Capsule().fill(T.fg).frame(width: x, height: 4)
        Circle().fill(T.fg).frame(width: 14, height: 14)
          .scaleEffect(hovering ? 1.15 : 1)
          .offset(x: x - 7)
      }
      .frame(height: 20)
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 0).onChanged { g in
        let v = max(0, min(1, g.location.x / w))
        value = v
        onChange(v)
      })
      .onHover { h in withAnimation(.easeOut(duration: 0.1)) { hovering = h } }
    }
    .frame(height: 20)
  }
}

struct ProgressBar: View {
  let fraction: Double
  var color: Color = T.fg
  var tick: Double? = nil
  var body: some View {
    GeometryReader { geo in
      ZStack(alignment: .leading) {
        Capsule().fill(T.track)
        Capsule().fill(color).frame(width: geo.size.width * max(0, min(1, fraction)))
        if let tick { Rectangle().fill(T.fg).frame(width: 2).offset(x: geo.size.width * tick - 1) }
      }
    }
    .frame(height: 6)
  }
}

/// Hoverable list row (icon, title, detail, trailing text/selected mark).
struct Row: View {
  var icon: UInt32? = nil
  let title: String
  var detail: String? = nil
  var trailing: String? = nil
  var selected = false
  var highlighted = false
  var dimmed = false
  var action: (() -> Void)? = nil
  @Local private var hover = false
  var body: some View {
    HStack(spacing: 10) {
      if let icon { Glyph(icon, size: 14, color: selected ? T.accent : T.fg) }
      VStack(alignment: .leading, spacing: 1) {
        Text(title).lineLimit(1).foregroundStyle(dimmed ? T.dim : (highlighted || selected ? T.accent : T.fg))
        if let detail { Text(detail).font(T.font(10)).foregroundStyle(T.dim).lineLimit(1) }
      }
      Spacer(minLength: 6)
      if let trailing { Text(trailing).font(T.font(11)).foregroundStyle(selected ? T.accent : T.dim) }
      if selected { Glyph(0xF012C, size: 12, color: T.accent) } // md-check
    }
    .padding(.horizontal, 10)
    .frame(minHeight: T.rowHeight)
    .background(Rectangle().fill(T.fg.opacity(highlighted || (hover && action != nil) ? T.hover : 0)))
    .contentShape(Rectangle())
    .onHover { hover = $0 }
    .onTapGesture { action?() }
  }
}

/// Small outlined action button.
struct ActionButton: View {
  let icon: UInt32
  let title: String
  let action: () -> Void
  @Local private var hover = false
  var body: some View {
    HStack(spacing: 6) { Glyph(icon, size: 12); Text(title).font(T.font(11)) }
      .padding(.horizontal, 10).frame(height: 26)
      .background(Rectangle().fill(T.fg.opacity(hover ? T.hover : 0.04)))
      .overlay(Rectangle().strokeBorder(hover ? T.fg.opacity(0.25) : T.line, lineWidth: 1))
      .contentShape(Rectangle())
      .onHover { hover = $0 }
      .onTapGesture(perform: action)
  }
}

struct Pill: View {
  let text: String
  var color: Color = T.accent
  var body: some View {
    Text(text).font(T.font(10, .bold)).foregroundStyle(color)
      .padding(.horizontal, 8).frame(height: 20)
      .overlay(Rectangle().strokeBorder(color.opacity(0.8), lineWidth: 1))
  }
}

struct StatCell: View {
  let label: String
  let value: String
  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(label).font(T.caption).foregroundStyle(T.dim)
      Text(value).font(T.font(13, .semibold)).lineLimit(1)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

// MARK: - @Local: drop-in for @State (the @State macro needs Xcode's SwiftUI macro plugin,
// which the Command Line Tools don't ship).
final class Box<V>: ObservableObject { @Published var v: V; init(_ v: V) { self.v = v } }
@propertyWrapper struct Local<V>: DynamicProperty {
  @StateObject private var box: Box<V>
  init(wrappedValue: V) { _box = StateObject(wrappedValue: Box(wrappedValue)) }
  var wrappedValue: V { get { box.v } nonmutating set { box.v = newValue } }
  var projectedValue: Binding<V> { Binding(get: { box.v }, set: { box.v = $0 }) }
}

/// A glyph's vector outline at a fixed point size, centred on its own bounding box.
struct GlyphOutline: Shape {
  let cp: UInt32
  let pt: CGFloat
  static let font = CTFontCreateWithName(T.fontName as CFString, 100, nil)
  static var cache: [UInt32: CGPath] = [:]
  static func path(_ cp: UInt32) -> CGPath? {
    if let p = cache[cp] { return p }
    var ch = Array(String(UnicodeScalar(cp).map(Character.init) ?? " ").utf16)
    var gl = [CGGlyph](repeating: 0, count: ch.count)
    guard CTFontGetGlyphsForCharacters(font, &ch, &gl, ch.count), let p = CTFontCreatePathForGlyph(font, gl[0], nil),
          !p.boundingBoxOfPath.isEmpty else { return nil }
    cache[cp] = p
    return p
  }
  static func exists(_ cp: UInt32) -> Bool { path(cp) != nil }
  static func width(_ cp: UInt32, _ pt: CGFloat) -> CGFloat { (path(cp)?.boundingBoxOfPath.width ?? 0) * pt / 100 }
  func path(in rect: CGRect) -> Path {
    guard let p = Self.path(cp) else { return Path() }
    let b = p.boundingBoxOfPath, k = pt / 100
    var t = CGAffineTransform(translationX: rect.midX, y: rect.midY)
      .scaledBy(x: k, y: -k)
      .translatedBy(x: -b.midX, y: -b.midY)
    return Path(p.copy(using: &t) ?? p)
  }
}
