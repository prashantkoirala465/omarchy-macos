import SwiftUI
import AppKit

struct MenuEntry: Identifiable {
  let id = UUID()
  let icon: UInt32
  let title: String
  var detail: String? = nil
  var sub: String? = nil            // submenu name
  var run: (() -> Void)? = nil
  var keepOpen = false
}

final class MenuModel: ObservableObject {
  @Published var stack: [String] = ["Go"]
  @Published var index = 0

  var title: String { stack.last ?? "Go" }

  func reset() { stack = ["Go"]; index = 0 }

  var entries: [MenuEntry] { Self.menu(title) }

  func activate(_ e: MenuEntry) {
    if let s = e.sub { stack.append(s); index = 0; return }
    if !e.keepOpen { PanelController.shared.close() }
    e.run?()
  }

  /// Keyboard: ↑/↓ move, ⏎/→ choose, ←/⌫ back. Returns true if handled.
  func key(_ ev: NSEvent) -> Bool {
    let list = entries
    switch ev.keyCode {
    case 125: index = min(list.count - 1, index + 1); return true
    case 126: index = max(0, index - 1); return true
    case 36, 76: if list.indices.contains(index) { activate(list[index]) }; return true
    case 124: if list.indices.contains(index), list[index].sub != nil { activate(list[index]) }; return true
    case 123, 51: back(); return true
    default: return false
    }
  }
  func back() {
    if stack.count > 1 { stack.removeLast(); index = 0 } else { PanelController.shared.close() }
  }

  // MARK: menu tree

  static let home = FileManager.default.homeDirectoryForCurrentUser.path
  static func edit(_ path: String) -> () -> Void {
    { sh("open -a Zed \(shellQuote(path)) 2>/dev/null || open -t \(shellQuote(path))") }
  }

  static func menu(_ name: String) -> [MenuEntry] {
    switch name {
    case "Go":
      return [
        .init(icon: 0xF003B, title: "Apps", run: { sh("$HOME/.local/bin/omacast show") }),
        .init(icon: 0xF14F7, title: "Learn", sub: "Learn"),
        .init(icon: 0xF03D8, title: "Style", sub: "Style"),
        .init(icon: 0xF0521, title: "Toggle", sub: "Toggle"),
        .init(icon: 0xF0493, title: "Setup", sub: "Setup"),
        .init(icon: 0xF06B0, title: "Update", sub: "Update"),
        .init(icon: 0xF0425, title: "System", sub: "System"),
      ]
    case "Learn":
      return [
        .init(icon: 0xF030C, title: "Keybindings", sub: "Keybindings"),
        .init(icon: 0xF14F7, title: "Rift docs", run: { sh("open https://acsandmann.github.io/rift-docs/") }),
        .init(icon: 0xF14F7, title: "SketchyBar docs", run: { sh("open https://felixkratz.github.io/SketchyBar/") }),
      ]
    case "Keybindings":
      return Keybinds.load().map { .init(icon: 0xF030C, title: $0.keys, detail: $0.action, run: nil, keepOpen: true) }
    case "Style":
      return [
        .init(icon: 0xF03D8, title: "Theme", detail: "Current: " + currentTheme(), run: {
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { PanelController.shared.toggle("themes") } }),
        .init(icon: 0xF0142, title: "Next theme", run: { sh("$HOME/.local/bin/theme next") }, keepOpen: false),
        .init(icon: 0xF0141, title: "Previous theme", run: { sh("$HOME/.local/bin/theme prev") }),
        .init(icon: 0xF050E, title: Display.darkMode ? "Light Mode" : "Dark Mode", run: { Display.setDarkMode(!Display.darkMode) }),
      ]
    case "Toggle":
      let night = Display.nightShift, dark = Display.darkMode
      return [
        .init(icon: 0xF0594, title: night ? "Day Light" : "Night Light", detail: night ? "Night Shift is on" : "Night Shift is off",
              run: { Display.setNightShift(!night); pushIndicators() }),
        .init(icon: 0xF050E, title: dark ? "Light Mode" : "Dark Mode", run: { Display.setDarkMode(!dark) }),
        .init(icon: 0xF0379, title: "Top Bar", detail: "Hide / show", run: { bar(["--bar", "hidden=toggle"]) }),
        .init(icon: 0xF14FB, title: "Window Borders", run: {
          sh("if pgrep -x borders >/dev/null; then launchctl bootout gui/$(id -u)/local.borders; else launchctl bootstrap gui/$(id -u) \(home)/Library/LaunchAgents/local.borders.plist; fi")
        }),
        .init(icon: 0xF0536, title: "Tiling on this Space", run: { sh("rift-cli execute space toggle-activated") }),
      ]
    case "Setup":
      return [
        .init(icon: 0xF05B7, title: "Rift", detail: "~/.config/rift/config.toml", run: edit("\(home)/.config/rift/config.toml")),
        .init(icon: 0xF05B7, title: "Top Bar", detail: "~/.config/sketchybar", run: edit("\(home)/.config/sketchybar")),
        .init(icon: 0xF05B7, title: "Borders", detail: "~/.config/borders/bordersrc", run: edit("\(home)/.config/borders/bordersrc")),
        .init(icon: 0xF05B7, title: "Alacritty", detail: "~/.config/alacritty/alacritty.toml", run: edit("\(home)/.config/alacritty/alacritty.toml")),
        .init(icon: 0xF05B7, title: "omarchy-macos", detail: "~/.local/share/omarchy-macos", run: edit("\(home)/.local/share/omarchy-macos")),
        .init(icon: 0xF0928, title: "Wi-Fi", run: { openPane("com.apple.wifi-settings-extension") }),
        .init(icon: 0xF00AF, title: "Bluetooth", run: { openPane("com.apple.BluetoothSettings") }),
        .init(icon: 0xF057E, title: "Sound", run: { openPane("com.apple.Sound-Settings.extension") }),
        .init(icon: 0xF0379, title: "Displays", run: { openPane("com.apple.Displays-Settings.extension") }),
        .init(icon: 0xF030C, title: "Keyboard", run: { openPane("com.apple.Keyboard-Settings.extension") }),
      ]
    case "Update":
      return [
        .init(icon: 0xF06B0, title: "omarchy-macos", detail: "Pull and rebuild", run: { openTerminal("$HOME/.local/bin/omarchy-macos update") }),
        .init(icon: 0xF06B0, title: "macOS", run: { openPane("com.apple.Software-Update-Settings.extension") }),
        .init(icon: 0xF0709, title: "Restart Rift", run: { sh("rift service restart") }),
        .init(icon: 0xF0709, title: "Restart Top Bar", run: { sh("brew services restart sketchybar") }),
        .init(icon: 0xF0709, title: "Restart Borders", run: { sh("launchctl kickstart -k gui/$(id -u)/local.borders") }),
        .init(icon: 0xF0709, title: "Restart Panels", run: { sh("launchctl kickstart -k gui/$(id -u)/local.barpanel") }),
      ]
    case "System":
      return [
        .init(icon: 0xF033E, title: "Lock", run: { Display.lockScreen() }),
        .init(icon: 0xF04B2, title: "Sleep", run: { sh("pmset sleepnow") }),
        .init(icon: 0xF0343, title: "Log Out…", run: { appleScript("tell application \"loginwindow\" to «event aevtrlgo»") }),
        .init(icon: 0xF0709, title: "Restart…", run: { appleScript("tell application \"loginwindow\" to «event aevtrrst»") }),
        .init(icon: 0xF0425, title: "Shut Down…", run: { appleScript("tell application \"loginwindow\" to «event aevtrsdn»") }),
      ]
    default: return []
    }
  }
  static func allLeaves() -> [MenuEntry] {
    ["Style", "Toggle", "Setup", "Update", "System", "Learn", "Keybindings"].flatMap { menu($0) }.filter { $0.sub == nil }
      + [menu("Go")[0]]
  }
}

enum Keybinds {
  struct Bind { let keys: String; let action: String }
  static func load() -> [Bind] {
    let path = MenuModel.home + "/.config/rift/config.toml"
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
    var out: [Bind] = []
    var section = ""
    for raw in text.split(separator: "\n") {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("[") { section = line; continue }
      guard section == "[keys]" || section.hasPrefix("[binding_modes"), line.hasPrefix("\"") else { continue }
      let parts = line.components(separatedBy: "\" = ")
      guard parts.count == 2 else { continue }
      var keys = String(parts[0].dropFirst())
        .replacingOccurrences(of: "comb1", with: "Alt + Shift")
        .replacingOccurrences(of: "MetaRight", with: "Right ⌘")
        .replacingOccurrences(of: "Meta", with: "⌘")
        .replacingOccurrences(of: "Alt", with: "⌥")
        .replacingOccurrences(of: "Shift", with: "⇧")
        .replacingOccurrences(of: "Ctrl", with: "⌃")
      if section.hasPrefix("[binding_modes.") {
        let mode = section.dropFirst("[binding_modes.".count).dropLast()
        keys = "\(mode): \(keys)"
      }
      var action = parts[1]
      if let hash = action.range(of: " #") { action = String(action[..<hash.lowerBound]) }
      action = action.replacingOccurrences(of: "\"", with: "").replacingOccurrences(of: "{ ", with: "")
        .replacingOccurrences(of: " }", with: "")
      if action.contains("exec =") {
        if let app = action.range(of: "-a, ") { action = "open " + action[app.upperBound...].replacingOccurrences(of: "]", with: "") }
        else if action.contains("Terminal") { action = "new Terminal window" }
      }
      out.append(.init(keys: keys, action: action))
    }
    return out
  }
}

struct MenuPanel: View {
  @ObservedObject var m: MenuModel
  var body: some View {
    let list = m.entries
    let wide = m.title == "Keybindings"
    PanelCard(width: wide ? 520 : 320, borderColor: T.fg) {
      HStack(spacing: 8) {
        Text(G(0xE900)).font(.custom("omarchy", size: 16)).foregroundStyle(T.fg)
        Text(m.title).font(T.title).foregroundStyle(T.dim)
        Spacer()
        if m.stack.count > 1 { Text("← back").font(T.font(10)).foregroundStyle(T.faint) }
      }
      Divider2()
      ScrollViewReader { proxy in
        ScrollView(.vertical, showsIndicators: false) {
          VStack(spacing: 2) {
            ForEach(Array(list.enumerated()), id: \.element.id) { i, e in
              Row(icon: e.icon, title: e.title, detail: e.detail,
                  trailing: e.sub != nil ? G(0xF0142) : nil, highlighted: i == m.index) { m.activate(e) }
                .id(i)
                .onHover { if $0 { m.index = i } }
            }
          }
        }
        .frame(maxHeight: wide ? 520 : 420)
        .fixedSize(horizontal: false, vertical: list.count < 14)
        .onChange(of: m.index) { _, i in withAnimation(.linear(duration: 0.05)) { proxy.scrollTo(i) } }
      }
    }
  }
}

func currentTheme() -> String {
  let f = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/theme/current")
  return (try? String(contentsOf: f, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "coolnight"
}
