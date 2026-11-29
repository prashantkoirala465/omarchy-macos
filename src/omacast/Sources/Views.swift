import Combine
import AppKit
import SwiftUI

// oma-cast's UI (LauncherWindow / ResultRow / ActionPanel / KeyHint / Alert / InfoPanel) in SwiftUI.
// Sizes are oma-cast's px values; colours follow the current theme (~/.local/state/theme/palette.json).

final class Palette {
  static let shared = Palette()
  private(set) var raw: [String: String] = [:]
  init() { reload() }
  func reload() {
    let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/theme/palette.json")
    if let d = try? Data(contentsOf: url), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
      raw = j.compactMapValues { $0 as? String }
    }
  }
  static func hexColor(_ hex: String) -> Color {
    let v = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")).prefix(6), radix: 16) ?? 0
    return Color(.sRGB, red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
  }
  func color(_ key: String, _ fb: UInt32) -> Color {
    let s = raw[key]?.trimmingCharacters(in: CharacterSet(charactersIn: "#")) ?? ""
    let v = UInt32(s.prefix(6), radix: 16) ?? fb
    return Color(.sRGB, red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
  }
}

enum L {
  static var bg: Color { Palette.shared.color("background", 0x1a1b26) }
  static var fg: Color { Palette.shared.color("foreground", 0xa9b1d6) }
  static var accent: Color { Palette.shared.color("accent", 0x7aa2f7) }
  static var sel: Color { fg.opacity(0.08) }
  static let danger = Color(.sRGB, red: 0xe0 / 255, green: 0x6c / 255, blue: 0x75 / 255)
  static let fontName = "JetBrainsMono Nerd Font"
  static func font(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .custom(fontName, size: s).weight(w) }
  // Omarchy style tokens (pt)
  static let caption: CGFloat = 11, bodySmall: CGFloat = 12.5, body: CGFloat = 13.5, title: CGFloat = 15, heading: CGFloat = 16
  static let radius: CGFloat = 10
  static let width: CGFloat = 750, height: CGFloat = 475, header: CGFloat = 66, footer: CGFloat = 42, row: CGFloat = 42
}

struct Logo: View {
  var size: CGFloat
  var body: some View {
    Text("\u{e900}").font(.custom("omarchy", size: size)).foregroundStyle(L.accent)
  }
}

struct KeyHint: View {
  let keys: String
  var body: some View {
    HStack(spacing: 3) {
      ForEach(Array(keys.split(separator: " ").enumerated()), id: \.offset) { _, k in
        Text(k == "Ctrl" ? "⌃" : k == "Shift" ? "⇧" : k == "Alt" ? "⌥" : String(k))
          .font(L.font(L.caption)).foregroundStyle(L.fg.opacity(0.75))
          .frame(minWidth: 20, minHeight: 19).padding(.horizontal, 3)
          .background(RoundedRectangle(cornerRadius: 4).fill(L.fg.opacity(0.1)))
      }
    }
  }
}

struct LauncherView: View {
  @ObservedObject var m = Model.shared
  private let blink = Timer.publish(every: 0.53, on: .main, in: .common).autoconnect()

  var body: some View {
    let _ = m.themeTick
    VStack(spacing: 0) {
      header
      Rectangle().fill(L.fg.opacity(0.12)).frame(height: 1)
      if m.hasDetail {
        HStack(spacing: 0) {
          list.frame(width: L.width * 0.4)
          Rectangle().fill(L.fg.opacity(0.12)).frame(width: 1)
          if m.view == .theme { ThemeDetail() } else { ClipboardDetail() }
        }
        .frame(maxHeight: .infinity)
      } else {
        list.frame(maxHeight: .infinity)
      }
      footer
    }
    .frame(width: L.width, height: L.height)
    .background(L.bg)
    .overlay(alignment: .bottomTrailing) {
      if m.actionsOpen { ActionPanel().padding(.trailing, 10).padding(.bottom, L.footer + 6) }
    }
    .overlay(alignment: .topTrailing) {
      if m.filterOpen { FilterPanel().padding(.trailing, 16).padding(.top, L.header + 4) }
    }
    .overlay { if m.aboutOpen, let r = m.current { AboutPanel(row: r) } }
    .overlay { if let a = m.alert { AlertView(title: a.title, message: a.message, primary: a.primary) } }
    .clipShape(RoundedRectangle(cornerRadius: L.radius))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg, lineWidth: 2))
    .onReceive(blink) { _ in m.caretOn.toggle() }
  }

  // MARK: header (search bar)

  var header: some View {
    HStack(spacing: 0) {
      Group {
        if m.view == .root { Logo(size: 22) }
        else {
          Text("\u{f060}").font(L.font(15)).foregroundStyle(L.fg.opacity(0.7))
            .contentShape(Rectangle()).onTapGesture { m.pop() }
        }
      }
      .frame(width: 28, height: 28)
      .padding(.leading, 18)
      HStack(spacing: 0) {
        if m.query.isEmpty {
          caret
          Text(m.placeholder).foregroundStyle(L.fg.opacity(0.45))
        } else {
          Text(m.query).foregroundStyle(L.fg).truncationMode(.head)
          caret.padding(.leading, 1)
        }
        if let r = m.current, let arg = r.arguments.first, m.view == .root {
          pill(arg).padding(.leading, 10)
        }
      }
      .font(L.font(L.heading * 1.15))
      .lineLimit(1)
      .padding(.leading, 12)
      Spacer(minLength: 12)
      if !m.filterOptions.isEmpty {
        HStack(spacing: 6) {
          Text(m.filterOptions.first { $0.0 == m.filter }?.1 ?? "All").opacity(m.filter == "all" ? 0.7 : 1)
          Text("▾").opacity(0.6)
        }
        .font(L.font(L.bodySmall)).foregroundStyle(L.fg)
        .padding(.horizontal, 10).frame(height: 28)
        .background(RoundedRectangle(cornerRadius: L.radius).fill(L.fg.opacity(m.filterOpen ? 0.12 : 0.06)))
        .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.12), lineWidth: 1))
        .onTapGesture { m.filterOpen.toggle(); m.filterSel = m.filterOptions.firstIndex { $0.0 == m.filter } ?? 0 }
        .padding(.trailing, 16)
      }
    }
    .frame(height: L.header)
  }

  var caret: some View {
    Rectangle().fill(L.accent).frame(width: 2, height: L.heading * 1.15 + 4)
      .opacity(m.caretOn && !m.actionsOpen && !m.argFocus ? 1 : 0)
  }

  func pill(_ arg: JSON) -> some View {
    let ph = (arg["placeholder"] as? String ?? "Query") + ((arg["required"] as? Bool ?? false) ? "" : " (optional)")
    return HStack(spacing: 0) {
      Text(m.argValue.isEmpty ? ph : m.argValue).opacity(m.argValue.isEmpty ? 0.5 : 1)
      if m.argFocus { Rectangle().fill(L.accent).frame(width: 2, height: L.body + 2).opacity(m.caretOn ? 1 : 0).padding(.leading, 1) }
    }
    .font(L.font(L.body)).foregroundStyle(L.fg)
    .padding(.horizontal, 10).frame(height: 28).frame(maxWidth: 220)
    .background(RoundedRectangle(cornerRadius: L.radius).fill(L.fg.opacity(m.argFocus ? 0.12 : 0.06)))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(m.argFocus ? L.accent : L.fg.opacity(0.15), lineWidth: 1))
    .onTapGesture { m.argFocus = true }
  }

  // MARK: list

  @ViewBuilder var list: some View {
    if case .alias(let id) = m.view {
      VStack(spacing: 8) {
        Logo(size: 30)
        Text("Set Alias").font(L.font(L.title)).foregroundStyle(L.fg)
        Text("Type a short alias for “\(m.engine.candidates.first { $0["id"] as? String == id }?["title"] as? String ?? id)”, then press ↵")
          .font(L.font(L.bodySmall)).foregroundStyle(L.fg.opacity(0.55))
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if m.sections.isEmpty {
      VStack(spacing: 8) {
        Logo(size: 30)
        Text(m.view == .history ? "No Calculations Yet" : m.view == .clipboard ? "No Clipboard Entries" : "No results").font(L.font(L.title)).foregroundStyle(L.fg)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else {
      ScrollViewReader { proxy in
        ScrollView(.vertical, showsIndicators: false) {
          LazyVStack(alignment: .leading, spacing: 0) {
            let starts = sectionStarts
            ForEach(Array(m.sections.enumerated()), id: \.element.id) { si, s in
              if !s.title.isEmpty {
                Text(s.title).font(L.font(L.caption, .semibold)).foregroundStyle(L.fg.opacity(0.5))
                  .padding(.leading, 12).padding(.bottom, 6).frame(height: 30, alignment: .bottomLeading)
              } else if si > 0 { Color.clear.frame(height: 6) }
              if m.isGrid {
                EmojiGrid(rows: s.rows, start: starts[si])
              } else {
                ForEach(Array(s.rows.enumerated()), id: \.element.id) { ri, r in
                  let idx = starts[si] + ri
                  ResultRow(row: r, selected: idx == m.selected)
                    .id(r.id)
                    .onHover { if $0 && !m.actionsOpen { m.selected = idx } }
                    .onTapGesture { m.selected = idx; m.perform(m.actions.first?.id ?? "open") }
                }
              }
            }
          }
          .padding(.horizontal, 8).padding(.vertical, 4)
        }
        .onChange(of: m.selected) { _, _ in
          if let t = m.scrollTarget ?? m.current?.id { withAnimation(nil) { proxy.scrollTo(m.isGrid ? gridLineId(t) : t) } }
          m.scrollTarget = nil
        }
        .onChange(of: m.query) { _, _ in if let f = m.flat.first { proxy.scrollTo(m.isGrid ? gridLineId(f.id) : f.id, anchor: .top) } }
      }
    }
  }

  var sectionStarts: [Int] {
    var out: [Int] = [], i = 0
    for s in m.sections { out.append(i); i += s.rows.count }
    return out
  }
  func gridLineId(_ id: String) -> String {
    var i = 0
    for s in m.sections {
      if let k = s.rows.firstIndex(where: { $0.id == id }) { return "\(s.id)-line-\(k / 8)" }
      i += s.rows.count
    }
    return id
  }

  // MARK: footer

  var footer: some View {
    HStack(spacing: 8) {
      if let t = m.toast {
        Text(t.failure ? "\u{f00d}" : "\u{f00c}").font(L.font(12)).foregroundStyle(t.failure ? L.danger : L.accent)
        Text(t.title).foregroundStyle(L.fg.opacity(0.9))
      } else if m.view != .root {
        Text(m.isGrid ? (m.current?.title ?? m.viewTitle) : m.viewTitle).foregroundStyle(L.fg.opacity(0.6))
      }
      Spacer()
      if m.current != nil || m.view != .root {
        Text(m.primaryTitle).foregroundStyle(L.fg)
        KeyHint(keys: "↵")
        if !m.actions.isEmpty {
          Rectangle().fill(L.fg.opacity(0.2)).frame(width: 1, height: 14)
          Text("Actions").foregroundStyle(L.fg.opacity(0.7))
          KeyHint(keys: "Ctrl K")
        }
      }
    }
    .font(L.font(L.bodySmall)).lineLimit(1)
    .padding(.leading, 16).padding(.trailing, 14)
    .frame(height: L.footer)
    .background(L.fg.opacity(0.04))
    .overlay(alignment: .top) { Rectangle().fill(L.fg.opacity(0.12)).frame(height: 1) }
  }
}

// MARK: - rows

struct RowIcon: View {
  let row: Row
  let selected: Bool
  var body: some View {
    Group {
      if row.kind == "app", let url = Engine.shared.appPaths[row.s("appId")] {
        Image(nsImage: IconCache.icon(url)).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
      } else if !row.glyph.isEmpty {
        Text(row.glyph).font(row.s("glyphFont") == "omarchy" ? .custom("omarchy", size: 14) : L.font(17))
          .foregroundStyle(selected ? L.accent : L.fg)
      } else {
        Logo(size: 14)
      }
    }
    .frame(width: 22, height: 22)
  }
}

enum IconCache {
  static var cache: [URL: NSImage] = [:]
  static func icon(_ url: URL) -> NSImage {
    if let i = cache[url] { return i }
    let i = NSWorkspace.shared.icon(forFile: url.path); i.size = NSSize(width: 44, height: 44)
    cache[url] = i
    return i
  }
}

struct ResultRow: View {
  let row: Row
  let selected: Bool
  var body: some View {
    if row.kind == "calculator" { CalculatorCard(row: row, selected: selected) }
    else {
      HStack(spacing: 0) {
        if row.kind != "theme" { RowIcon(row: row, selected: selected).padding(.leading, 12) }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(row.title).font(L.font(L.title)).foregroundStyle(selected ? L.accent : L.fg)
          if !row.subtitle.isEmpty {
            Text(row.subtitle).font(L.font(L.body)).foregroundStyle(L.fg.opacity(0.5))
          }
        }
        .lineLimit(1).truncationMode(.tail)
        .padding(.leading, row.kind == "theme" ? 12 : 10)
        Spacer(minLength: 10)
        HStack(spacing: 10) {
          if !row.alias.isEmpty {
            Text(row.alias).font(L.font(L.caption)).foregroundStyle(L.fg.opacity(0.7))
              .padding(.horizontal, 6).padding(.vertical, 2)
              .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(L.fg.opacity(0.3), lineWidth: 1))
          }
          if row.isFavorite { Text("\u{f005}").font(L.font(L.caption)).foregroundStyle(L.accent.opacity(0.8)) }
          if row.checked { Text("✓").font(L.font(L.body)).foregroundStyle(L.accent) }
          if !row.typeLabel.isEmpty { Text(row.typeLabel).font(L.font(L.bodySmall)).foregroundStyle(L.fg.opacity(0.45)) }
        }
        .padding(.trailing, 12)
      }
      .frame(height: L.row)
      .background(RoundedRectangle(cornerRadius: L.radius).fill(selected ? L.sel : .clear))
      .opacity((row.c["disabled"] as? Bool ?? false) ? 0.45 : 1)
      .contentShape(Rectangle())
    }
  }
}

struct CalculatorCard: View {
  let row: Row
  let selected: Bool
  var body: some View {
    HStack(spacing: 0) {
      half(row.s("calcInput"), caption: row.s("calcInputCaption"), answer: false)
      ZStack {
        Circle().fill(L.fg.opacity(0.08)).frame(width: 28, height: 28)
        Text("→").font(L.font(L.body)).foregroundStyle(L.fg.opacity(0.7))
      }
      .frame(width: 40)
      half(row.s("calcResult"), caption: row.s("calcResultCaption"), answer: true)
    }
    .frame(height: 118)
    .background(RoundedRectangle(cornerRadius: L.radius).fill(selected ? L.sel : L.fg.opacity(0.04)))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(selected ? 0 : 0.08), lineWidth: 1))
    .contentShape(Rectangle())
  }
  func half(_ text: String, caption: String, answer: Bool) -> some View {
    VStack(spacing: 8) {
      Text(text).font(L.font(L.heading * 1.25, answer ? .semibold : .regular))
        .foregroundStyle(answer && selected ? L.accent : L.fg)
        .lineLimit(1).minimumScaleFactor(0.6)
      if !caption.isEmpty {
        Text(caption).font(L.font(L.caption)).foregroundStyle(L.fg.opacity(0.7)).lineLimit(1)
          .padding(.horizontal, 8).padding(.vertical, 3)
          .background(Capsule().fill(L.fg.opacity(0.08)))
      }
    }
    .padding(.horizontal, 12)
    .frame(maxWidth: .infinity)
  }
}

struct EmojiGrid: View {
  @ObservedObject var m = Model.shared
  let rows: [Row]
  let start: Int
  var body: some View {
    let cell = (L.width - 16) / 8
    VStack(spacing: 0) {
      ForEach(0 ..< (rows.count + 7) / 8, id: \.self) { line in
        HStack(spacing: 0) {
          ForEach(0 ..< 8, id: \.self) { col in
            let i = line * 8 + col
            if i < rows.count {
              let idx = start + i, cur = idx == m.selected
              Text(rows[i].s("symbol")).font(.system(size: cell * 0.86 * 0.5))
                .frame(width: cell - 6, height: cell * 0.86 - 6)
                .background(RoundedRectangle(cornerRadius: L.radius).fill(cur ? L.sel : L.fg.opacity(0.04)))
                .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(cur ? L.accent : .clear, lineWidth: 2))
                .frame(width: cell, height: cell * 0.86)
                .contentShape(Rectangle())
                .onHover { if $0 && !m.actionsOpen { m.selected = idx } }
                .onTapGesture { m.selected = idx; m.perform("paste") }
            } else { Color.clear.frame(width: cell, height: cell * 0.86) }
          }
        }
        .id("\(m.sections.first { $0.rows.first?.id == rows.first?.id }?.id ?? "")-line-\(line)")
      }
    }
  }
}

// MARK: - popups

struct ActionPanel: View {
  @ObservedObject var m = Model.shared
  var body: some View {
    let list = m.filteredActions
    VStack(spacing: 0) {
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 0) {
          ForEach(Array(list.enumerated()), id: \.element.id) { i, a in
            if i > 0 && list[i - 1].section != a.section {
              Rectangle().fill(L.fg.opacity(0.1)).frame(height: 1).padding(.vertical, 4)
            }
            HStack(spacing: 0) {
              Text(a.icon).font(a.icon == "\u{e900}" ? .custom("omarchy", size: 13) : L.font(13)).foregroundStyle(L.fg.opacity(0.75))
                .frame(width: 18).padding(.leading, 10)
              Text(a.title).font(L.font(L.body)).foregroundStyle(L.fg).lineLimit(1).padding(.leading, 8)
              Spacer(minLength: 8)
              if !a.shortcut.isEmpty { KeyHint(keys: a.shortcut).padding(.trailing, 8) }
            }
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: L.radius).fill(i == m.actionSel ? L.sel : .clear))
            .contentShape(Rectangle())
            .onHover { if $0 { m.actionSel = i } }
            .onTapGesture { m.perform(a.id) }
          }
        }
        .padding(6)
      }
      .frame(maxHeight: 300)
      .fixedSize(horizontal: false, vertical: true)
      Rectangle().fill(L.fg.opacity(0.1)).frame(height: 1)
      HStack(spacing: 0) {
        Text(m.actionQuery.isEmpty ? "Search for actions…" : m.actionQuery)
          .foregroundStyle(L.fg.opacity(m.actionQuery.isEmpty ? 0.45 : 1))
        Spacer()
      }
      .font(L.font(L.body)).padding(.horizontal, 14).frame(height: 38)
    }
    .frame(width: 340)
    .background(RoundedRectangle(cornerRadius: L.radius).fill(L.bg))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.15), lineWidth: 1))
    .shadow(color: .black.opacity(0.5), radius: 20, y: 12)
  }
}

struct FilterPanel: View {
  @ObservedObject var m = Model.shared
  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(m.filterOptions.enumerated()), id: \.offset) { i, o in
        HStack(spacing: 0) {
          Text(o.0 == m.filter ? "✓" : "").font(L.font(13)).foregroundStyle(L.accent).frame(width: 18).padding(.leading, 10)
          Text(o.1).font(L.font(L.body)).foregroundStyle(L.fg).padding(.leading, 8)
          Spacer()
        }
        .frame(height: 34)
        .background(RoundedRectangle(cornerRadius: L.radius).fill(i == m.filterSel ? L.sel : .clear))
        .contentShape(Rectangle())
        .onHover { if $0 { m.filterSel = i } }
        .onTapGesture { m.filter = o.0; m.filterOpen = false; m.refresh() }
      }
    }
    .padding(6)
    .frame(width: 240)
    .background(RoundedRectangle(cornerRadius: L.radius).fill(L.bg))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.15), lineWidth: 1))
    .shadow(color: .black.opacity(0.5), radius: 20, y: 12)
  }
}

struct AboutPanel: View {
  let row: Row
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(row.title).font(L.font(L.body, .bold)).foregroundStyle(L.fg)
      Rectangle().fill(L.fg.opacity(0.1)).frame(height: 1)
      ForEach(Array(Engine.shared.about(row).enumerated()), id: \.offset) { _, kv in
        HStack(alignment: .top, spacing: 0) {
          Text(kv.0).foregroundStyle(L.fg.opacity(0.55)).frame(width: 100, alignment: .leading)
          Text(kv.1).foregroundStyle(L.fg).lineLimit(2)
          Spacer(minLength: 0)
        }
        .font(L.font(L.bodySmall))
      }
    }
    .padding(12)
    .frame(width: 400)
    .background(RoundedRectangle(cornerRadius: L.radius).fill(L.bg))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.15), lineWidth: 1))
    .shadow(color: .black.opacity(0.5), radius: 20, y: 12)
  }
}

struct AlertView: View {
  @ObservedObject var m = Model.shared
  let title: String, message: String, primary: String
  var body: some View {
    ZStack {
      Color.black.opacity(0.35)
      VStack(spacing: 10) {
        Text(title).font(L.font(L.title, .bold)).foregroundStyle(L.fg)
        Text(message).font(L.font(L.bodySmall)).foregroundStyle(L.fg.opacity(0.7)).multilineTextAlignment(.center)
        HStack(spacing: 8) {
          button("Cancel", key: "Esc", fill: L.fg.opacity(0.08), text: L.fg) { m.alert = nil }
          button(primary, key: "↵", fill: L.danger.opacity(0.85), text: .white) { let a = m.alert; m.alert = nil; a?.run() }
        }
        .padding(.top, 6)
      }
      .padding(18)
      .frame(width: 320)
      .background(RoundedRectangle(cornerRadius: L.radius).fill(L.bg))
      .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.18), lineWidth: 1))
    }
  }
  func button(_ t: String, key: String, fill: Color, text: Color, _ action: @escaping () -> Void) -> some View {
    HStack(spacing: 6) { Text(t).font(L.font(L.bodySmall)).foregroundStyle(text); KeyHint(keys: key) }
      .frame(maxWidth: .infinity).frame(height: 34)
      .background(RoundedRectangle(cornerRadius: L.radius).fill(fill))
      .contentShape(Rectangle()).onTapGesture(perform: action)
  }
}

struct ThemeDetail: View {
  @ObservedObject var m = Model.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let r = m.current {
        let slug = String(r.id.dropFirst("theme:".count))
        if let img = NSImage(contentsOf: ThemeList.preview(slug)) {
          Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: L.radius))
            .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.2), lineWidth: 1))
        }
        Text("Information").font(L.font(L.bodySmall, .bold)).foregroundStyle(L.fg.opacity(0.7)).padding(.top, 4)
        info("Theme", r.title)
        if r.checked { info("Status", "Current theme") }
        Spacer(minLength: 0)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
  func info(_ l: String, _ v: String) -> some View {
    HStack(spacing: 0) {
      Text(l).foregroundStyle(L.fg.opacity(0.55)).frame(width: 100, alignment: .leading)
      Text(v).foregroundStyle(L.fg)
      Spacer(minLength: 0)
    }
    .font(L.font(L.bodySmall))
  }
}

struct ClipboardDetail: View {
  @ObservedObject var m = Model.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let r = m.current, let e = Clipboard.shared.entry(r.id),
         let d = Engine.shared.call("ClipboardHistory", "detail", [e]) as? JSON {
        let img = d["image"] as? String ?? "", color = d["color"] as? String ?? "", text = d["text"] as? String ?? ""
        Group {
          if !img.isEmpty, let i = NSImage(contentsOfFile: img) {
            Image(nsImage: i).resizable().aspectRatio(contentMode: .fit).frame(maxWidth: .infinity, maxHeight: 170)
          } else if !color.isEmpty {
            HStack(spacing: 12) {
              RoundedRectangle(cornerRadius: L.radius).fill(Palette.hexColor(color)).frame(width: 96, height: 96)
                .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg.opacity(0.2), lineWidth: 1))
              Text(color).font(L.font(L.title)).foregroundStyle(L.fg)
            }
          } else {
            ScrollView { Text(text).font(L.font(L.bodySmall)).foregroundStyle(L.fg).frame(maxWidth: .infinity, alignment: .topLeading).textSelection(.enabled) }
              .frame(maxHeight: 170)
          }
        }
        Rectangle().fill(L.fg.opacity(0.12)).frame(height: 1)
        Text("Information").font(L.font(L.bodySmall, .bold)).foregroundStyle(L.fg.opacity(0.7))
        ForEach(Array((d["info"] as? [JSON] ?? []).enumerated()), id: \.offset) { _, kv in
          HStack(spacing: 0) {
            Text(kv["label"] as? String ?? "").foregroundStyle(L.fg.opacity(0.55)).frame(width: 110, alignment: .leading)
            Text(kv["value"] as? String ?? "").foregroundStyle(L.fg).lineLimit(1)
            Spacer(minLength: 0)
          }
          .font(L.font(L.bodySmall))
        }
        Spacer(minLength: 0)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}
