import AppKit
import SwiftUI

// Launcher state and behaviour, following oma-cast's LauncherWindow.qml (handleKey, views,
// action panel, alerts, toasts, argument pills, history recall).

enum ViewKind: Equatable { case root, emoji, theme, history, clipboard, alias(String) }

struct Toast { let title: String; let failure: Bool }

final class Model: ObservableObject {
  static let shared = Model()
  let engine = Engine.shared

  @Published var view: ViewKind = .root
  @Published var query = ""
  @Published var filter = "all"
  @Published var sections: [Section] = []
  @Published var selected = 0
  @Published var actionsOpen = false
  @Published var actionQuery = ""
  @Published var actionSel = 0
  @Published var aboutOpen = false
  @Published var filterOpen = false
  @Published var filterSel = 0
  @Published var alert: (title: String, message: String, primary: String, run: () -> Void)? = nil
  @Published var toast: Toast? = nil
  @Published var argFocus = false
  @Published var argValue = ""
  @Published var themeTick = 0
  @Published var caretOn = true
  var historyIndex = -1
  var onClose: () -> Void = {}
  var scrollTarget: String? = nil

  /// Selectable rows in display order (all rows are selectable).
  var flat: [Row] { sections.flatMap(\.rows) }
  var current: Row? { let f = flat; return f.indices.contains(selected) ? f[selected] : nil }
  var isGrid: Bool { view == .emoji }
  var hasDetail: Bool { view == .theme || view == .clipboard }

  var placeholder: String {
    switch view {
    case .root: return "Search for apps and commands…"
    case .emoji: return "Search Emoji & Symbols…"
    case .theme: return "Search themes…"
    case .history: return "Search calculations…"
    case .clipboard: return "Type to filter entries…"
    case .alias: return "Type an alias, then press ↵"
    }
  }
  var viewTitle: String {
    switch view {
    case .root: return "omacast"
    case .emoji: return "Search Emoji & Symbols"
    case .theme: return "Switch Theme"
    case .history: return "Calculator History"
    case .clipboard: return "Clipboard History"
    case .alias: return "Set Alias"
    }
  }
  var filterOptions: [(String, String)] {
    switch view {
    case .root: return [("all", "All"), ("applications", "Applications"), ("commands", "Commands")]
    case .emoji: return [("all", "All")] + ["Smileys & Emotion", "People & Body", "Animals & Nature", "Food & Drink", "Travel & Places", "Activities", "Objects", "Symbols", "Flags"].map { ($0, $0) }
    case .clipboard: return [("all", "All Types"), ("text", "Text"), ("image", "Images"), ("file", "Files"), ("link", "Links"), ("color", "Colors")]
    default: return []
    }
  }

  // MARK: refresh

  func refresh(keepSelection: Bool = false) {
    let prev = current?.id
    switch view {
    case .root: sections = engine.rootSections(query, filter: filter)
    case .emoji: sections = engine.emojiSections(query, filter: filter)
    case .theme: sections = engine.themeSections(query)
    case .history: sections = engine.historySections(query)
    case .clipboard: sections = engine.clipboardSections(query, filter: filter)
    case .alias: sections = []
    }
    if keepSelection, let prev, let i = flat.firstIndex(where: { $0.id == prev }) { selected = i } else { selected = 0 }
    scrollTarget = current?.id
    if argFocus, current?.arguments.isEmpty ?? true { argFocus = false }
  }

  func open() {
    Palette.shared.reload(); themeTick += 1
    engine.reload()
    engine.refreshRates()
    refresh()
  }

  func resetToRoot() {
    view = .root; query = ""; filter = "all"; closePopups(); argFocus = false; argValue = ""; historyIndex = -1
    refresh()
  }

  func push(_ v: ViewKind) {
    view = v; query = ""; filter = "all"; closePopups(); argFocus = false; argValue = ""
    refresh()
    if v == .theme, let i = flat.firstIndex(where: { $0.checked }) { selected = i; scrollTarget = current?.id }
  }
  func pop() {
    if view == .root { return }
    view = .root; query = ""; filter = "all"; closePopups(); refresh()
  }
  func closePopups() { actionsOpen = false; aboutOpen = false; filterOpen = false; actionQuery = ""; actionSel = 0 }

  func setQuery(_ q: String) {
    query = q; historyIndex = -1
    if !argFocus { argValue = "" }
    refresh()
  }

  // MARK: actions

  var actions: [Action] {
    guard let r = current else { return [] }
    if case .alias = view { return [] }
    return engine.actions(for: r)
  }
  var filteredActions: [Action] {
    let q = actionQuery.lowercased()
    return q.isEmpty ? actions : actions.filter { $0.title.lowercased().contains(q) }
  }
  var primaryTitle: String {
    if case .alias = view { return "Save Alias" }
    return actions.first?.title ?? "Open"
  }

  func showToast(_ t: String, failure: Bool = false) {
    toast = Toast(title: t, failure: failure)
    let mine = t
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { if self.toast?.title == mine { self.toast = nil } }
  }

  func close() { onClose() }

  func copy(_ s: String) {
    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
  }
  /// Copy, close, then paste into the app underneath (needs Accessibility for the ⌘V).
  func paste(_ s: String, keepPasteboard: Bool = false) {
    if !keepPasteboard { copy(s) }
    close()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
      let src = CGEventSource(stateID: .combinedSessionState)
      let d = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: true); d?.flags = .maskCommand
      let u = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: false); u?.flags = .maskCommand
      d?.post(tap: .cghidEventTap); u?.post(tap: .cghidEventTap)
    }
  }

  func perform(_ actionId: String, on row: Row? = nil) {
    guard let row = row ?? current else { return }
    closePopups()
    if let c = engine.confirmation(row, action: actionId) {
      alert = (c["title"] as? String ?? "", c["message"] as? String ?? "", c["primary"] as? String ?? "OK", { [weak self] in self?.execute(actionId, row) })
      return
    }
    execute(actionId, row)
  }

  private func execute(_ a: String, _ row: Row) {
    let id = row.id
    switch a {
    case "favorite-add", "favorite-remove", "favorite-up", "favorite-down":
      engine.favorites(id, a); refresh(keepSelection: true)
      showToast(a == "favorite-add" ? "Added to Favorites" : a == "favorite-remove" ? "Removed from Favorites" : "Moved")
      return
    case "set-alias": push(.alias(id)); query = row.alias; return
    case "remove-alias": engine.setting(id, "alias", nil); refresh(keepSelection: true); showToast("Alias Removed"); return
    case "reset-ranking": engine.resetRanking(id); refresh(keepSelection: true); showToast("Ranking Reset"); return
    case "disable": engine.setting(id, "enabled", false); refresh(); showToast("Command Disabled"); return
    case "copy-id": copy(row.s("appId")); showToast("Copied to Clipboard"); return
    case "copy-command": copy(row.s("action")); showToast("Copied to Clipboard"); return
    default: break
    }

    switch row.kind {
    case "app":
      engine.recordVisit(id, term: query)
      openApp(row.s("appId"), newWindow: a == "open-new")
      finish()
    case "omarchy-action":
      engine.recordVisit(id, term: query)
      Catalog.run(row.s("action")); finish()
    case "builtin":
      engine.recordVisit(id, term: query)
      let run = row.c["run"] as? JSON ?? [:]
      if let p = run["push"] as? JSON {
        switch p["kind"] as? String ?? "" {
        case "emoji": push(.emoji)
        case "theme": push(.theme)
        case "calculator-history": push(.history)
        case "clipboard": push(.clipboard)
        default: break
        }
      } else if let local = run["local"] as? String {
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
          switch local {
          case "pick-color": ColorPicker.pick()
          case "notes": NotesWindow.show()
          case "notes-new": NotesWindow.show(new: true)
          case "notes-search": NotesWindow.show(browse: true)
          default: break
          }
        }
      } else if let url = run["url"] as? String {
        if !row.arguments.isEmpty && argValue.trimmingCharacters(in: .whitespaces).isEmpty {
          argFocus = true; return
        }
        let name = row.arguments.first?["name"] as? String ?? "query"
        if let u = URL(string: engine.fillArguments(url, [name: argValue])) { NSWorkspace.shared.open(u) }
        finish()
      }
    case "fallback":
      if let u = engine.fallbackURL(row, query: query) { NSWorkspace.shared.open(u) }
      finish()
    case "calculator", "calculator-history":
      let ans = row.kind == "calculator" ? row.s("calcResult") : row.title
      let q = row.kind == "calculator" ? row.s("calcInput") : row.subtitle
      if row.kind == "calculator" && a != "open-history" { engine.saveCalculation(row) }
      switch a {
      case "paste-answer": paste(ans)
      case "copy-question-answer": copy("\(q) = \(ans)"); showToast("Copied to Clipboard")
      case "open-history": push(.history)
      case "delete-entry":
        let hid = row.s("historyId")
        engine.calcHistory.value.removeAll { (($0 as? JSON)?["id"] as? String) == hid }
        engine.calcHistory.save(); refresh(keepSelection: true); showToast("Entry Deleted")
      case "delete-all-entries": engine.calcHistory.value = []; engine.calcHistory.save(); refresh()
      default: copy(ans); showToast("Copied Answer"); hudClose()
      }
    case "emoji":
      let sym = row.s("symbol")
      switch a {
      case "copy": engine.useEmoji(sym); copy(sym); hudClose()
      case "copy-name": copy(row.title); showToast("Copied Name")
      case "pin", "unpin": engine.toggleEmojiPin(String(row.id.dropFirst("emoji:".count))); refresh(keepSelection: true)
      case "remove-recent":
        var r = engine.emojiState.value["recent"] as? [String] ?? []
        r.removeAll { $0 == String(row.id.dropFirst("emoji:".count)) }
        engine.emojiState.value["recent"] = r; engine.emojiState.save(); refresh()
      case "clear-recent": engine.emojiState.value["recent"] = []; engine.emojiState.save(); refresh()
      default:
        if a.hasPrefix("tone:") { engine.emojiState.value["tone"] = String(a.dropFirst(5)); engine.emojiState.save(); refresh(keepSelection: true); return }
        engine.useEmoji(String(row.id.dropFirst("emoji:".count))); paste(sym)
      }
    case "clipboard":
      let cid = String(id.dropFirst("clipboard:".count))
      guard let e = Clipboard.shared.entry(id) else { return }
      switch a {
      case "copy": Clipboard.shared.copy(e); showToast("Copied to Clipboard"); hudClose()
      case "open-link":
        let t = (e["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("/") { NSWorkspace.shared.open(URL(fileURLWithPath: t.components(separatedBy: "\n")[0])) }
        else if let u = URL(string: t) { NSWorkspace.shared.open(u) }
        close()
      case "pin", "unpin": Clipboard.shared.setPinned(cid, a == "pin"); refresh(keepSelection: true)
      case "delete-entry": Clipboard.shared.delete(cid); refresh(keepSelection: true); showToast("Entry Deleted")
      case "delete-all-entries":
        alert = ("Delete All Entries", "This removes every unpinned entry from Clipboard History.", "Delete All", { [weak self] in
          Clipboard.shared.deleteAll(); self?.refresh() })
      default:
        Clipboard.shared.copy(e); paste(e["type"] as? String == "image" ? "" : (e["text"] as? String ?? ""), keepPasteboard: true)
      }
    case "theme":
      let slug = String(id.dropFirst("theme:".count))
      Catalog.run("$HOME/.local/bin/theme set \(slug)")
      finish()
    default: break
    }
  }

  private func hudClose() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.close() } }

  private func finish() {
    if view == .root { engine.pushHistory(query) }
    close()
  }

  func openApp(_ bundleId: String, newWindow: Bool) {
    guard let url = engine.appPaths[bundleId] else { return }
    if !newWindow, let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first {
      running.activate(options: [.activateAllWindows])
      // no windows open (e.g. closed but still running) → let the app reopen one
      NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
      return
    }
    if newWindow {
      Catalog.run("open -na \(url.path.replacingOccurrences(of: " ", with: "\\ "))")
    } else {
      NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
  }

  func saveAlias() {
    guard case .alias(let id) = view else { return }
    let a = query.trimmingCharacters(in: .whitespaces).lowercased()
    engine.setting(id, "alias", a.isEmpty ? nil : a)
    pop(); showToast(a.isEmpty ? "Alias Removed" : "Alias Saved")
  }

  // MARK: selection

  func move(_ d: Int) {
    let n = flat.count
    guard n > 0 else { return }
    selected = max(0, min(n - 1, selected + d))
    scrollTarget = current?.id
  }
  func jumpSection(_ d: Int) {
    var starts: [Int] = [], i = 0
    for s in sections { starts.append(i); i += s.rows.count }
    guard !starts.isEmpty else { return }
    if d > 0 { if let n = starts.first(where: { $0 > selected }) { selected = n } }
    else if let cur = starts.last(where: { $0 <= selected }) {
      if let prev = starts.last(where: { $0 < cur }) { selected = prev } else { selected = cur }
    }
    scrollTarget = current?.id
  }

  // MARK: keyboard (LauncherWindow.qml handleKey)

  func handle(_ e: NSEvent) -> Bool {
    let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
    let ctrl = f.contains(.control), cmd = f.contains(.command), shift = f.contains(.shift), alt = f.contains(.option)
    let mod = ctrl || cmd   // oma-cast's Ctrl shortcuts also work with ⌘ on macOS
    let chars = e.charactersIgnoringModifiers?.lowercased() ?? ""
    let kc = e.keyCode
    let enter = kc == 36 || kc == 76, esc = kc == 53, up = kc == 126, down = kc == 125, left = kc == 123, right = kc == 124
    let tab = kc == 48, back = kc == 51

    if let al = alert {
      if esc { alert = nil } else if enter { alert = nil; al.run() }
      return true
    }
    if esc {
      if aboutOpen { aboutOpen = false } else if filterOpen { filterOpen = false } else if actionsOpen { actionsOpen = false; actionQuery = "" }
      else if argFocus { argFocus = false } else if shift { resetToRoot() }
      else if !query.isEmpty { setQuery("") } else if view != .root { pop() } else { close() }
      return true
    }
    // popups
    if aboutOpen { if mod && chars == "k" && shift { aboutOpen = false }; return true }
    if filterOpen {
      let opts = filterOptions
      if up || (ctrl && chars == "p") { filterSel = (filterSel - 1 + opts.count) % opts.count }
      else if down || (ctrl && chars == "n") { filterSel = (filterSel + 1) % opts.count }
      else if enter { filter = opts[filterSel].0; filterOpen = false; refresh() }
      else if mod && chars == "p" { filterOpen = false }
      return true
    }
    if actionsOpen {
      let list = filteredActions
      if mod && chars == "k" && !shift { actionsOpen = false; actionQuery = ""; return true }
      if up || (ctrl && chars == "p") { if !list.isEmpty { actionSel = (actionSel - 1 + list.count) % list.count } }
      else if down || (ctrl && chars == "n") { if !list.isEmpty { actionSel = (actionSel + 1) % list.count } }
      else if enter { if list.indices.contains(actionSel) { perform(list[actionSel].id) } }
      else if back { if !actionQuery.isEmpty { actionQuery.removeLast(); actionSel = 0 } }
      else if let t = e.characters, !mod, t.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }), !t.isEmpty { actionQuery += t; actionSel = 0 }
      return true
    }
    // global shortcuts
    if mod && chars == "k" { if shift { if current != nil { aboutOpen = true } } else if current != nil && !actions.isEmpty { actionsOpen = true; actionSel = 0 }; return true }
    if ctrl && chars == "p" && !filterOptions.isEmpty { filterOpen = true; filterSel = max(0, filterOptions.firstIndex { $0.0 == filter } ?? 0); return true }
    if cmd && chars == "v" || ctrl && chars == "v" {
      let s = (NSPasteboard.general.string(forType: .string) ?? "").replacingOccurrences(of: "\n", with: " ")
      if argFocus { argValue += s } else { setQuery(query + s) }
      return true
    }
    if mod, let n = Int(chars), (1...9).contains(n) { if flat.indices.contains(n - 1) { selected = n - 1; perform(actions.first?.id ?? "open") }; return true }
    if mod && shift && chars == "f" { if let r = current { perform(r.isFavorite ? "favorite-remove" : "favorite-add", on: r) }; return true }
    if mod && shift && chars == "c" { if let a = actions.first(where: { $0.shortcut == "Ctrl Shift C" }) { perform(a.id) }; return true }
    if mod && shift && chars == "p" { if let a = actions.first(where: { $0.shortcut == "Ctrl Shift P" }) { perform(a.id) }; return true }
    if mod && chars == "d" { if let a = actions.first(where: { $0.shortcut == (shift ? "Ctrl Shift D" : "Ctrl D") }) { perform(a.id) }; return true }
    if alt && shift && chars == "d" { if actions.contains(where: { $0.id == "disable" }) { perform("disable") }; return true }
    if ctrl && alt && (up || down) { if let r = current, r.isFavorite { perform(up ? "favorite-up" : "favorite-down", on: r) }; return true }
    if mod && back { if argFocus { argValue = "" } else { setQuery("") }; return true }
    if ctrl && chars == "[" { pop(); return true }

    // argument pill
    if tab { if let r = current, !r.arguments.isEmpty { argFocus.toggle() }; return true }

    if enter {
      if case .alias = view { saveAlias(); return true }
      let acts = actions
      if shift, acts.contains(where: { $0.id == "open-new" }) { perform("open-new") }
      else if mod && shift { if acts.count > 2 { perform(acts[2].id) } }
      else if mod { if acts.count > 1 { perform(acts[1].id) } }
      else if let a = acts.first { perform(a.id) }
      return true
    }

    // navigation
    if ctrl && (up || down) { jumpSection(up ? -1 : 1); return true }
    if isGrid && (left || right) && !argFocus { move(left ? -1 : 1); return true }
    if up || (ctrl && chars == "p") || (cmd && chars == "k") {
      if view == .root && (query.isEmpty || historyIndex >= 0) && selected == 0 {
        let h = engine.history
        if historyIndex + 1 < h.count { historyIndex += 1; query = h[historyIndex]; refresh() }
        return true
      }
      move(isGrid ? -8 : -1); return true
    }
    if down || (ctrl && chars == "n") {
      if historyIndex >= 0 && selected == 0 {
        historyIndex -= 1; query = historyIndex >= 0 ? engine.history[historyIndex] : ""; refresh(); return true
      }
      move(isGrid ? 8 : 1); return true
    }
    if kc == 116 { move(-8); return true }   // page up
    if kc == 121 { move(8); return true }    // page down

    if back {
      if argFocus { if argValue.isEmpty { argFocus = false } else { argValue.removeLast() }; return true }
      if query.isEmpty { if view != .root { pop() } } else { setQuery(String(query.dropLast())) }
      return true
    }
    if mod || ctrl { return true }
    if let t = e.characters, !t.isEmpty, t.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && $0.value < 0xF700 }) {
      if argFocus { argValue += t } else { setQuery(query + t) }
      return true
    }
    return true
  }
}
