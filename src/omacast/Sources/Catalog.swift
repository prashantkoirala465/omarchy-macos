import AppKit

// The macOS stand-in for Omarchy's menu: commands for this setup (theme, wallpaper, bar panels,
// Rift windows, capture, system), shaped like oma-cast's menu candidates (kind "omarchy-action",
// breadcrumb subtitle, Nerd Font glyph). Top-level items show on the empty root; nested ones
// only when searching, as in oma-cast.

struct AppEntry { let id: String; let name: String; let url: URL; let keywords: [String] }

enum Catalog {
  static let home = NSHomeDirectory()

  static func apps() -> [AppEntry] {
    let dirs = ["/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities",
                "\(home)/Applications", "/System/Library/CoreServices/Applications"]
    var seen = Set<String>(), out: [AppEntry] = []
    func add(_ url: URL) {
      guard let b = Bundle(url: url), let id = b.bundleIdentifier, !seen.contains(id) else { return }
      if (b.infoDictionary?["LSUIElement"] as? Bool) == true || (b.infoDictionary?["LSBackgroundOnly"] as? Bool) == true { return }
      seen.insert(id)
      let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
      var kw: [String] = []
      if let n = b.infoDictionary?["CFBundleName"] as? String, n != name { kw.append(n) }
      out.append(AppEntry(id: id, name: name, url: url, keywords: kw))
    }
    for d in dirs {
      guard let items = try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: d), includingPropertiesForKeys: nil) else { continue }
      for u in items where u.pathExtension == "app" { add(u) }
    }
    add(URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"))
    return out
  }

  struct Cmd { let id: String; let title: String; let crumbs: [String]; let glyph: UInt32; let run: String; var keywords: [String] = [] }

  static func commands() -> [JSON] {
    let bp = "$HOME/.local/bin/bp"
    var list: [Cmd] = [
      // Style
      Cmd(id: "style.background-next", title: "Next Background", crumbs: ["Style", "Background"], glyph: 0xF02E9, run: "$HOME/.local/bin/theme bg next", keywords: ["wallpaper"]),
      Cmd(id: "style.background-prev", title: "Previous Background", crumbs: ["Style", "Background"], glyph: 0xF02E9, run: "$HOME/.local/bin/theme bg prev", keywords: ["wallpaper"]),
      Cmd(id: "style.theme-picker", title: "Theme Picker", crumbs: ["Style"], glyph: 0xF03D8, run: "$HOME/.local/bin/barpanel toggle themes"),
      // Toggle
      Cmd(id: "toggle.nightlight", title: "Nightlight", crumbs: ["Toggle"], glyph: 0xF0594, run: "\(bp) night", keywords: ["night shift", "blue light"]),
      Cmd(id: "toggle.wifi", title: "Wi-Fi", crumbs: ["Toggle"], glyph: 0xF05A9, run: "d=$(networksetup -listallhardwareports | awk '/Wi-Fi/{getline; print $2}'); if networksetup -getairportpower $d | grep -q On; then networksetup -setairportpower $d off; else networksetup -setairportpower $d on; fi", keywords: ["wireless", "network"]),
      Cmd(id: "toggle.bluetooth", title: "Bluetooth", crumbs: ["Toggle"], glyph: 0xF00AF, run: "\(bp) btpower"),
      Cmd(id: "toggle.top-bar", title: "Top Bar", crumbs: ["Toggle"], glyph: 0xF0D99, run: "sketchybar --bar hidden=toggle", keywords: ["sketchybar", "waybar"]),
      Cmd(id: "toggle.dark-mode", title: "Dark Mode", crumbs: ["Toggle"], glyph: 0xF0599, run: "osascript -e 'tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode'"),
      // Panels (the bar's Omarchy panels)
      Cmd(id: "panel.calendar", title: "Calendar", crumbs: ["Panels"], glyph: 0xF00ED, run: "\(bp) toggle clock", keywords: ["clock", "date"]),
      Cmd(id: "panel.audio", title: "Audio", crumbs: ["Panels"], glyph: 0xF057E, run: "\(bp) toggle audio", keywords: ["sound", "volume"]),
      Cmd(id: "panel.network", title: "Network", crumbs: ["Panels"], glyph: 0xF05A9, run: "\(bp) toggle network", keywords: ["wifi"]),
      Cmd(id: "panel.bluetooth", title: "Bluetooth", crumbs: ["Panels"], glyph: 0xF00AF, run: "\(bp) toggle bluetooth"),
      Cmd(id: "panel.battery", title: "Battery", crumbs: ["Panels"], glyph: 0xF0079, run: "\(bp) toggle power", keywords: ["power"]),
      Cmd(id: "panel.display", title: "Display", crumbs: ["Panels"], glyph: 0xF0379, run: "\(bp) toggle display", keywords: ["brightness", "resolution"]),
      // Windows (Rift)
      Cmd(id: "window.fullscreen", title: "Fullscreen", crumbs: ["Window"], glyph: 0xF0293, run: "$HOME/.local/bin/rift-fullscreen"),
      Cmd(id: "window.float", title: "Toggle Floating", crumbs: ["Window"], glyph: 0xF05B2, run: "rift-cli execute window toggle-float"),
      Cmd(id: "window.close", title: "Close Window", crumbs: ["Window"], glyph: 0xF0156, run: "rift-cli execute window close"),
      // Capture
      Cmd(id: "capture.screenshot-region", title: "Screenshot Region", crumbs: ["Capture"], glyph: 0xF0100, run: "screencapture -i -c", keywords: ["screen", "snip"]),
      Cmd(id: "capture.screenshot-window", title: "Screenshot Window", crumbs: ["Capture"], glyph: 0xF0100, run: "screencapture -i -w -c"),
      Cmd(id: "capture.screenshot-display", title: "Screenshot Display", crumbs: ["Capture"], glyph: 0xF0100, run: "screencapture \"$HOME/Desktop/Screenshot $(date '+%Y-%m-%d at %H.%M.%S').png\""),
      Cmd(id: "capture.screenrecord", title: "Screen Recording", crumbs: ["Capture"], glyph: 0xF0A1E, run: "open -b com.apple.screencaptureui", keywords: ["record", "video"]),
      Cmd(id: "capture.color", title: "Color Picker", crumbs: ["Capture"], glyph: 0xF0266, run: "open -a 'Digital Color Meter'"),
      // Setup
      Cmd(id: "setup.rift", title: "Rift Config", crumbs: ["Setup"], glyph: 0xF0493, run: "open -a Zed \"$HOME/.config/rift/config.toml\"", keywords: ["keybindings", "window manager"]),
      Cmd(id: "setup.bar", title: "Bar Config", crumbs: ["Setup"], glyph: 0xF0493, run: "open -a Zed \"$HOME/.config/sketchybar\"", keywords: ["sketchybar"]),
      Cmd(id: "setup.alacritty", title: "Alacritty Config", crumbs: ["Setup"], glyph: 0xF0493, run: "open -a Zed \"$HOME/.config/alacritty/alacritty.toml\"", keywords: ["terminal"]),
      Cmd(id: "setup.reload-bar", title: "Restart Bar", crumbs: ["Setup"], glyph: 0xF0450, run: "sketchybar --reload"),
      Cmd(id: "setup.settings", title: "System Settings", crumbs: ["Setup"], glyph: 0xF0493, run: "open -b com.apple.systempreferences"),
      // Update
      Cmd(id: "update.brew", title: "Homebrew Packages", crumbs: ["Update"], glyph: 0xF01DA, run: "open -na Alacritty --args -e /bin/zsh -lc 'brew update && brew upgrade; echo; read -s -k \"?Done. Press any key.\"'"),
      // Trash
      Cmd(id: "system.empty-trash", title: "Empty Trash", crumbs: ["System"], glyph: 0xF0A7A, run: "osascript -e 'tell application \"Finder\" to empty trash'"),
      // System
      Cmd(id: "system.lock", title: "Lock Screen", crumbs: ["System"], glyph: 0xF033E, run: "@lock"),
      Cmd(id: "system.suspend", title: "Sleep", crumbs: ["System"], glyph: 0xF04B2, run: "pmset sleepnow", keywords: ["suspend"]),
      Cmd(id: "system.logout", title: "Log Out", crumbs: ["System"], glyph: 0xF0343, run: "osascript -e 'tell application \"loginwindow\" to «event aevtrlgo»'"),
      Cmd(id: "system.reboot", title: "Restart", crumbs: ["System"], glyph: 0xF0709, run: "osascript -e 'tell application \"loginwindow\" to «event aevtrrst»'", keywords: ["reboot"]),
      Cmd(id: "system.shutdown", title: "Shut Down", crumbs: ["System"], glyph: 0xF0425, run: "osascript -e 'tell application \"loginwindow\" to «event aevtrsdn»'", keywords: ["power off"]),
      // Learn
      Cmd(id: "learn.manual", title: "Omarchy Manual", crumbs: ["Learn"], glyph: 0xF00BA, run: "open https://learn.omacom.io/2/the-omarchy-manual"),
    ]
    for t in ThemeList.all() {
      list.append(Cmd(id: "style.theme.\(t)", title: t.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " "),
                      crumbs: ["Style", "Theme"], glyph: 0xF03D8, run: "$HOME/.local/bin/theme set \(t)"))
    }
    let current = ThemeList.current()
    return list.map { c in
      [
        "id": "omarchy:" + c.id, "type": "command", "kind": "omarchy-action",
        "title": c.title, "subtitle": c.crumbs.joined(separator: " › "),
        "keywords": c.keywords + c.crumbs, "typeLabel": "Command",
        "action": c.run, "glyph": String(UnicodeScalar(c.glyph)!), "glyphFont": "",
        "checked": c.id == "style.theme.\(current)",
        "rootSearch": ["when": "searching"],
      ] as JSON
    }
  }

  /// Run a catalog command's shell line (or a built-in like @lock).
  static func run(_ line: String) {
    if line == "@lock" { lockScreen(); return }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/zsh")
    p.arguments = ["-lc", line]
    var env = ProcessInfo.processInfo.environment
    env["PATH"] = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    p.environment = env
    try? p.run()
  }

  static func lockScreen() {
    // SACLockScreenImmediate from login.framework (what the Lock Screen menu item calls)
    guard let h = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_NOW),
          let sym = dlsym(h, "SACLockScreenImmediate") else { run("pmset displaysleepnow"); return }
    typealias F = @convention(c) () -> Int32
    _ = unsafeBitCast(sym, to: F.self)()
  }
}
