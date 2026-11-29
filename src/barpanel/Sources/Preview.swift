import AppKit

/// Draws a theme as a desktop, like Omarchy's `omarchy agent look theme`: the first wallpaper (or the
/// Omarchy logo wallpaper), the bar, an active terminal and an inactive editor in the theme's colors.
/// Used for OmaCast's theme previews and for `theme check`.
///   barpanel render-preview <palette.json> <wallpaper-or-""> <out.png>
enum ThemePreview {
  static func render(palette: String, wallpaper: String, out: String) -> Bool {
    guard let data = FileManager.default.contents(atPath: palette),
          let p = (try? JSONSerialization.jsonObject(with: data)) as? [String: String] else { return false }
    func col(_ k: String, _ a: CGFloat = 1) -> NSColor {
      let h = (p[k] ?? p["foreground"] ?? "#ffffff").trimmingCharacters(in: CharacterSet(charactersIn: "#"))
      let v = UInt32(h.prefix(6), radix: 16) ?? 0
      return NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                     blue: CGFloat(v & 0xff) / 255, alpha: a)
    }
    func argb(_ s: String?) -> NSColor? {   // "0xAARRGGBB" from the borders config
      guard let s, let v = UInt32(s.replacingOccurrences(of: "0x", with: ""), radix: 16) else { return nil }
      return NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                     blue: CGFloat(v & 0xff) / 255, alpha: CGFloat(v >> 24) / 255)
    }

    let W = 2560, H = 1440
    let u: CGFloat = CGFloat(W) / 1440   // layout in a 1440x810 desktop, scaled up
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0),
          let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return false }
    let flipped = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
    ctx.cgContext.translateBy(x: 0, y: CGFloat(H)); ctx.cgContext.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = flipped
    defer { NSGraphicsContext.restoreGraphicsState() }
    let full = NSRect(x: 0, y: 0, width: W, height: H)

    // Wallpaper, aspect-filled; otherwise the logo wallpaper `theme` draws for themes without one.
    if !wallpaper.isEmpty, let img = NSImage(contentsOfFile: wallpaper) {
      let s = img.size, k = max(full.width / s.width, full.height / s.height)
      let src = NSRect(x: (s.width - full.width / k) / 2, y: (s.height - full.height / k) / 2,
                       width: full.width / k, height: full.height / k)
      img.draw(in: full, from: src, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
    } else {
      NSGradient(starting: col("background"), ending: col("darker_background"))?.draw(in: full, relativeCenterPosition: .zero)
      logo(at: NSPoint(x: full.midX, y: full.midY), size: CGFloat(H) * 0.16, color: col("accent", 0.9))
    }

    let mono = { (size: CGFloat, bold: Bool) -> NSFont in
      NSFont(name: bold ? "JetBrainsMonoNF-Bold" : "JetBrainsMonoNF-Regular", size: size * u)
        ?? NSFont(name: "JetBrainsMono Nerd Font", size: size * u)
        ?? .monospacedSystemFont(ofSize: size * u, weight: bold ? .bold : .regular)
    }
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ c: NSColor, size: CGFloat = 12, bold: Bool = false) -> CGFloat {
      let a = NSAttributedString(string: s, attributes: [.font: mono(size, bold), .foregroundColor: c])
      a.draw(at: NSPoint(x: x * u, y: y * u))
      return x + a.size().width / u
    }
    func runs(_ parts: [(String, String, Bool)], _ x: CGFloat, _ y: CGFloat, size: CGFloat = 12) {
      var cx = x
      for (s, k, b) in parts { cx = text(s, cx, y, col(k), size: size, bold: b) }
    }
    func window(_ r: NSRect, border: NSColor) {
      let rr = NSRect(x: r.minX * u, y: r.minY * u, width: r.width * u, height: r.height * u)
      let path = NSBezierPath(roundedRect: rr, xRadius: 8 * u, yRadius: 8 * u)
      col("background", 0.96).setFill(); path.fill()
      border.setStroke(); path.lineWidth = 2 * u; path.stroke()
    }

    // Bar (28 px, Omarchy's layout): logo + workspaces | clock | status icons
    col("background").setFill(); NSRect(x: 0, y: 0, width: CGFloat(W), height: 28 * u).fill()
    logo(at: NSPoint(x: 20 * u, y: 14 * u), size: 15 * u, color: col("foreground"))
    for (i, n) in ["1", "2", "3", "4"].enumerated() {
      _ = text(n, 44 + CGFloat(i) * 24, 6.5, i == 0 ? col("accent") : col("foreground", 0.55), size: 12, bold: i == 0)
    }
    let clock = "Sun 11:42 PM"
    _ = text(clock, 720 - CGFloat(clock.count) * 3.6, 6.5, col("foreground"), size: 12)
    var ix: CGFloat = 1440 - 22
    for g in ["\u{F0079}", "\u{F05A9}", "\u{F057E}", "\u{F075A}"] { _ = text(g, ix, 5.5, col("foreground"), size: 13); ix -= 26 }

    // Active terminal (left), inactive editor and palette (right)
    let active = argb(p["border_active"]) ?? col("accent")
    let inactive = argb(p["border_inactive"]) ?? NSColor(srgbRed: 0x59 / 255, green: 0x59 / 255, blue: 0x59 / 255, alpha: 0.67)
    let gap: CGFloat = 10, top: CGFloat = 28 + gap, bottom: CGFloat = 810 - gap
    let leftW: CGFloat = 1440 * 0.52
    window(NSRect(x: gap, y: top, width: leftW - gap * 1.5, height: bottom - top), border: active)
    let rx = leftW + gap / 2, rw = 1440 - rx - gap, mid = top + (bottom - top) * 0.58
    window(NSRect(x: rx, y: top, width: rw, height: mid - top - gap / 2), border: inactive)
    window(NSRect(x: rx, y: mid + gap / 2, width: rw, height: bottom - mid - gap / 2), border: inactive)

    // Terminal contents
    var y = top + 18, x0 = gap + 18
    let lh: CGFloat = 19
    runs([("~/projects/omarchy ", "cyan", true), ("main ", "cyan", false), ("❯ ", "cyan", true), ("ls", "foreground", false)], x0, y); y += lh
    runs([("bin  ", "blue", true), ("config  ", "blue", true), ("themes  ", "blue", true), ("README.md  ", "foreground", false),
          ("install.sh", "green", true)], x0, y); y += lh * 1.6
    runs([("~/projects/omarchy ", "cyan", true), ("main ", "cyan", false), ("❯ ", "cyan", true), ("git log --oneline -4", "foreground", false)], x0, y); y += lh
    for (h, m) in [("3f9c2a1", "Add the theme preview renderer"), ("b71e0d4", "Follow the theme in Zed"),
                   ("09ad5e7", "Speed test gauges"), ("e44c18b", "Wi-Fi share card")] {
      runs([(h + " ", "yellow", false), (m, "foreground", false)], x0, y); y += lh
    }
    y += lh * 0.6
    runs([("~/projects/omarchy ", "cyan", true), ("main ", "cyan", false), ("❯ ", "cyan", true), ("make test", "foreground", false)], x0, y); y += lh
    runs([("✓ ", "green", true), ("palette    ", "foreground", false), ("28 keys", "dark_foreground", false)], x0, y); y += lh
    runs([("✓ ", "green", true), ("contrast   ", "foreground", false), ("all readable", "dark_foreground", false)], x0, y); y += lh
    runs([("! ", "yellow", true), ("warning    ", "foreground", false), ("one wallpaper is small", "dark_foreground", false)], x0, y); y += lh
    runs([("✗ ", "red", true), ("failed     ", "foreground", false), ("nothing, really", "dark_foreground", false)], x0, y); y += lh * 1.6
    // terminal color blocks, normal and bright
    let names = ["red", "yellow", "green", "cyan", "blue", "magenta"]
    for (row, prefix) in ["", "bright_"].enumerated() {
      for (i, n) in names.enumerated() {
        col(prefix + n).setFill()
        NSRect(x: (x0 + CGFloat(i) * 46) * u, y: (y + CGFloat(row) * 26) * u, width: 40 * u, height: 20 * u).fill()
      }
    }
    y += 64
    runs([("~/projects/omarchy ", "cyan", true), ("main ", "cyan", false), ("❯ ", "cyan", true)], x0, y)
    col("foreground").setFill()
    NSRect(x: (x0 + 186) * u, y: (y + 1) * u, width: 8 * u, height: 16 * u).fill()

    // Editor contents
    x0 = rx + 18; y = top + 16
    let code: [[(String, String, Bool)]] = [
      [("// Draw the theme as a desktop", "muted", false)],
      [("import ", "bright_magenta", false), ("SwiftUI", "yellow", false)],
      [("", "foreground", false)],
      [("struct ", "bright_magenta", false), ("Preview", "yellow", false), (": ", "dark_foreground", false), ("View ", "yellow", false), ("{", "dark_foreground", false)],
      [("  let ", "bright_magenta", false), ("name", "foreground", false), (" = ", "bright_blue", false), ("\"\(p["name"] ?? "omarchy")\"", "green", false)],
      [("  var ", "bright_magenta", false), ("gap", "foreground", false), (": ", "dark_foreground", false), ("CGFloat", "yellow", false), (" = ", "bright_blue", false), ("10", "orange", false)],
      [("  var ", "bright_magenta", false), ("body", "foreground", false), (": ", "dark_foreground", false), ("some ", "bright_magenta", false), ("View ", "yellow", false), ("{", "dark_foreground", false)],
      [("    render", "blue", false), ("(", "dark_foreground", false), ("name", "foreground", false), (", ", "dark_foreground", false), ("live", "cyan", false), (": ", "dark_foreground", false), ("true", "orange", false), (")", "dark_foreground", false)],
      [("  }", "dark_foreground", false)],
      [("}", "dark_foreground", false)],
    ]
    for (i, line) in code.enumerated() {
      _ = text(String(format: "%2d", i + 1), x0, y, col("muted"), size: 11)
      runs(line, x0 + 28, y, size: 11.5)
      y += 18
    }

    // Palette window: accent + the colors, labeled
    x0 = rx + 18; y = mid + gap / 2 + 16
    _ = text(p["name"] ?? "", x0, y, col("bright_foreground"), size: 13, bold: true)
    _ = text(p["mode"] ?? "", x0 + rw - 70, y, col("muted"), size: 11)
    y += 26
    let chips = ["accent", "red", "orange", "yellow", "green", "cyan", "blue", "magenta"]
    let cw = (rw - 36 - CGFloat(chips.count - 1) * 8) / CGFloat(chips.count)
    for (i, k) in chips.enumerated() {
      let cx = x0 + CGFloat(i) * (cw + 8)
      col(k).setFill()
      NSBezierPath(roundedRect: NSRect(x: cx * u, y: y * u, width: cw * u, height: 46 * u), xRadius: 4 * u, yRadius: 4 * u).fill()
      _ = text(k, cx, y + 52, col("dark_foreground"), size: 9.5)
    }
    y += 80
    let bars = ["background", "lighter_background", "selection", "muted", "foreground", "bright_foreground"]
    let bw = (rw - 36) / CGFloat(bars.count)
    for (i, k) in bars.enumerated() {
      col(k).setFill()
      NSRect(x: (x0 + CGFloat(i) * bw) * u, y: y * u, width: bw * u, height: 22 * u).fill()
    }
    col("muted", 0.5).setStroke()
    NSBezierPath(rect: NSRect(x: x0 * u, y: y * u, width: (rw - 36) * u, height: 22 * u)).stroke()

    NSGraphicsContext.current?.flushGraphics()
    guard let png = rep.representation(using: .png, properties: [:]) else { return false }
    return (try? png.write(to: URL(fileURLWithPath: out))) != nil
  }

  /// The Omarchy logo glyph (omarchy.ttf, U+E900), centered on `at`.
  static func logo(at c: NSPoint, size: CGFloat, color: NSColor) {
    let font = CTFontCreateWithName("omarchy" as CFString, size, nil)
    var ch: [UniChar] = [0xE900], glyph: [CGGlyph] = [0]
    guard CTFontGetGlyphsForCharacters(font, &ch, &glyph, 1), let path = CTFontCreatePathForGlyph(font, glyph[0], nil),
          let g = NSGraphicsContext.current?.cgContext else { return }
    let b = path.boundingBox
    g.saveGState()
    g.translateBy(x: c.x, y: c.y); g.scaleBy(x: 1, y: -1)   // glyph paths are y-up
    g.translateBy(x: -b.midX, y: -b.midY)
    g.addPath(path); g.setFillColor(color.cgColor); g.fillPath()
    g.restoreGState()
  }
}
