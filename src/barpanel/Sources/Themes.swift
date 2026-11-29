import SwiftUI
import AppKit
import CoreText

// MARK: - Theme picker (grid of Omarchy preview images)

struct ThemeInfo: Identifiable { let id: String; let preview: NSImage?; let accent: Color; let bg: Color; let fg: Color }

enum ThemeStore {
  static let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/themes")
  static var cache: [String: NSImage] = [:]

  static func all() -> [ThemeInfo] {
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
      .filter { FileManager.default.fileExists(atPath: dir.appendingPathComponent("\($0)/colors.toml").path) }
      .sorted()
    return names.map { n in
      let colors = (try? String(contentsOf: dir.appendingPathComponent("\(n)/colors.toml"), encoding: .utf8)) ?? ""
      func c(_ key: String, _ fb: UInt32) -> Color {
        guard let r = colors.range(of: "(?m)^\(key)\\s*=\\s*\"#([0-9a-fA-F]{6})", options: .regularExpression) else { return Color(hex: fb) }
        let hex = colors[r].suffix(6)
        return Color(hex: UInt32(hex, radix: 16) ?? fb)
      }
      return ThemeInfo(id: n, preview: thumb(n), accent: c("accent", 0x0FC5ED), bg: c("background", 0x011423), fg: c("foreground", 0xCBE0F0))
    }
  }

  /// Small cached thumbnail so the grid stays light on memory.
  static func thumb(_ n: String) -> NSImage? {
    if let i = cache[n] { return i }
    guard let src = NSImage(contentsOf: dir.appendingPathComponent("\(n)/preview.png")) else { return nil }
    let size = NSSize(width: 200, height: 125)
    let img = NSImage(size: size)
    img.lockFocus()
    NSGraphicsContext.current?.imageInterpolation = .high
    let s = src.size, scale = max(size.width / s.width, size.height / s.height)
    let w = s.width * scale, h = s.height * scale
    src.draw(in: NSRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
    img.unlockFocus()
    cache[n] = img
    return img
  }

  static func pretty(_ n: String) -> String {
    n.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
  }
}

struct ThemesPanel: View {
  @Local private var current = currentTheme()
  @Local private var applying: String? = nil
  private let themes = ThemeStore.all()
  var body: some View {
    PanelCard(width: 700) {
      Hero(icon: 0xF03D8, title: "Themes", meta: "Current: \(ThemeStore.pretty(current)) · applies to terminal, bar, borders, btop, Neovim, Zed, wallpaper")
      ScrollView(.vertical, showsIndicators: false) {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(150), spacing: 14), count: 4), spacing: 14) {
          ForEach(themes) { t in
            ThemeTile(t: t, selected: t.id == current, busy: applying == t.id) {
              applying = t.id
              DispatchQueue.global().async {
                run(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/theme").path, ["set", t.id])
                DispatchQueue.main.async { applying = nil; current = currentTheme() }
              }
            }
          }
        }
        .padding(2)
      }
      .frame(height: 470)
    }
  }
}

struct ThemeTile: View {
  let t: ThemeInfo; let selected: Bool; let busy: Bool; let action: () -> Void
  @Local private var hover = false
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      ZStack {
        if let p = t.preview {
          Image(nsImage: p).resizable().aspectRatio(contentMode: .fill)
        } else {
          t.bg.overlay(Text("Aa").font(T.font(22, .bold)).foregroundStyle(t.fg))
        }
        if busy { Color.black.opacity(0.45); Text("Applying…").font(T.font(11, .bold)).foregroundStyle(.white) }
      }
      .frame(width: 150, height: 94)
      .clipShape(Rectangle())
      .overlay(Rectangle().strokeBorder(selected ? T.accent : (hover ? T.fg.opacity(0.4) : T.line), lineWidth: selected ? 2 : 1))
      HStack(spacing: 6) {
        Circle().fill(t.accent).frame(width: 8, height: 8)
        Text(ThemeStore.pretty(t.id)).font(T.font(11, selected ? .bold : .regular)).lineLimit(1)
        Spacer()
        if selected { Glyph(0xF012C, size: 11, color: T.accent) }
      }
    }
    .scaleEffect(hover ? 1.03 : 1)
    .animation(.easeOut(duration: 0.12), value: hover)
    .contentShape(Rectangle())
    .onHover { hover = $0 }
    .onTapGesture(perform: action)
  }
}

// MARK: - Wallpaper from a palette (Omarchy logo in the accent color on the background)

enum Wallpaper {
  static func render(to path: String, bg: String, bg2: String, accent: String) -> Bool {
    func cg(_ h: String) -> CGColor {
      let v = UInt32(h.trimmingCharacters(in: CharacterSet(charactersIn: "#")).prefix(6), radix: 16) ?? 0
      return CGColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255, blue: CGFloat(v & 0xff) / 255, alpha: 1)
    }
    let screen = NSScreen.main
    let scale = screen?.backingScaleFactor ?? 2
    let w = Int((screen?.frame.width ?? 1440) * scale), h = Int((screen?.frame.height ?? 900) * scale)
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
    // Soft radial gradient: background in the middle, darker toward the edges.
    let grad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [cg(bg), cg(bg2)] as CFArray, locations: [0, 1])!
    ctx.setFillColor(cg(bg2)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.drawRadialGradient(grad, startCenter: CGPoint(x: w / 2, y: h / 2), startRadius: 0,
                           endCenter: CGPoint(x: w / 2, y: h / 2), endRadius: CGFloat(max(w, h)) * 0.75, options: [])
    // Omarchy logo glyph, centered.
    let size = CGFloat(h) * 0.16
    let font = CTFontCreateWithName("omarchy" as CFString, size, nil)
    var ch: [UniChar] = [0xE900], glyph: [CGGlyph] = [0]
    if CTFontGetGlyphsForCharacters(font, &ch, &glyph, 1), let path = CTFontCreatePathForGlyph(font, glyph[0], nil) {
      let b = path.boundingBox
      ctx.saveGState()
      ctx.translateBy(x: CGFloat(w) / 2 - b.midX, y: CGFloat(h) / 2 - b.midY)
      ctx.addPath(path)
      ctx.setFillColor(cg(accent).copy(alpha: 0.9)!)
      ctx.fillPath()
      ctx.restoreGState()
    }
    guard let img = ctx.makeImage(),
          let data = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) else { return false }
    return (try? data.write(to: URL(fileURLWithPath: path))) != nil
  }
}

func currentTheme() -> String {
  let f = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/theme/current")
  return (try? String(contentsOf: f, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "tokyo-night"
}
