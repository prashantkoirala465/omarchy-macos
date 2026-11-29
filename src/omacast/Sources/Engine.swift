import AppKit
import JavaScriptCore

// OmaCast back end: runs oma-cast's own JS core (Ranker, Frecency, RootSearch, Calculator,
// Emoji, ClipboardHistory, Themes — MIT, typecraft-dev/oma-cast) in JavaScriptCore, and
// supplies the macOS side: installed apps, the command catalog, persistence and execution.

typealias JSON = [String: Any]

struct Row: Identifiable {
  let c: JSON
  var id: String { c["id"] as? String ?? UUID().uuidString }
  func s(_ k: String) -> String { c[k] as? String ?? "" }
  var title: String { s("title") }
  var subtitle: String { s("subtitle") }
  var kind: String { s("kind") }
  var typeLabel: String { s("typeLabel") }
  var glyph: String { s("glyph") }
  var alias: String { s("alias") }
  var checked: Bool { c["checked"] as? Bool ?? false }
  var isFavorite: Bool { c["favoriteOrder"] is NSNumber && !(c["favoriteOrder"] is NSNull) }
  var arguments: [JSON] { c["arguments"] as? [JSON] ?? [] }
}

struct Section: Identifiable {
  let id: String
  let title: String
  let rows: [Row]
}

struct Action: Identifiable, Hashable {
  let id: String
  let title: String
  let shortcut: String
  let section: String
  let icon: String
}

enum Paths {
  static let home = FileManager.default.homeDirectoryForCurrentUser
  static let data = home.appendingPathComponent(".local/share/omacast")
  static let resources = Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")
}

/// A JSON file in ~/.local/share/omacast.
final class Store<T> {
  let url: URL
  var value: T
  init(_ name: String, _ empty: T) {
    url = Paths.data.appendingPathComponent(name)
    if let d = try? Data(contentsOf: url), let v = try? JSONSerialization.jsonObject(with: d) as? T { value = v } else { value = empty }
  }
  func save() {
    try? FileManager.default.createDirectory(at: Paths.data, withIntermediateDirectories: true)
    if let d = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]) { try? d.write(to: url, options: .atomic) }
  }
}

final class Engine {
  static let shared = Engine()
  let js = JSContext()!
  private var mod: [String: JSValue] = [:]

  // persisted (same files/shapes oma-cast uses)
  let commands = Store<[String: Any]>("commands.json", [:])     // per-id settings: alias, favoriteOrder, enabled
  let frecency = Store<[String: Any]>("frecency.json", [:])     // per-id {anchor, openedAt, searchTerms}
  let calcHistory = Store<[Any]>("calculator-history.json", [])
  let emojiState = Store<[String: Any]>("emoji.json", ["recent": [], "pinned": [], "tone": "none"])
  let rootHistory = Store<[Any]>("search-history.json", [])

  private(set) var candidates: [JSON] = []
  private(set) var appPaths: [String: URL] = [:]   // bundle id -> .app
  private(set) var emojiList: Any = []

  init() {
    js.exceptionHandler = { _, e in NSLog("omacast js: \(e?.toString() ?? "?")") }
    for m in ["Ranker", "Frecency", "OmarchyMenu", "Calculator", "RootSearch", "Emoji", "ClipboardHistory", "Themes"] {
      let url = Paths.resources.appendingPathComponent("js/\(m).js")
      guard let src = try? String(contentsOf: url, encoding: .utf8) else { NSLog("missing \(url.path)"); continue }
      js.evaluateScript("var \(m) = (function(){ var module = {exports:{}}; \(src)\n; return module.exports })();")
      mod[m] = js.objectForKeyedSubscript(m)
    }
    js.evaluateScript("var deps = {Ranker: Ranker, Frecency: Frecency, OmarchyMenu: OmarchyMenu};")
    if let raw = try? String(contentsOf: Paths.resources.appendingPathComponent("data/emoji.json"), encoding: .utf8) {
      emojiList = (call("Emoji", "parse", [raw, "[]"]) as? JSON)?["list"] ?? []
    }
    reload()
  }

  @discardableResult
  func call(_ m: String, _ f: String, _ args: [Any]) -> Any? {
    guard let fn = mod[m]?.objectForKeyedSubscript(f), !fn.isUndefined else { return nil }
    return fn.call(withArguments: args)?.toObject()
  }

  // MARK: catalog

  func reload() {
    var list: [JSON] = []
    for b in (mod["RootSearch"]?.objectForKeyedSubscript("BUILTINS").toArray() ?? []) {
      guard var c = call("RootSearch", "builtinCandidate", [b]) as? JSON, let id = c["id"] as? String else { continue }
      if id == "builtin:omarchy-menu" { continue }        // no Omarchy menu on macOS
      if id == "builtin:switch-theme" { c["subtitle"] = "Theme" }
      list.append(c)
    }
    list += [
      ["id": "builtin:pick-color", "type": "command", "kind": "builtin", "title": "Pick Color", "subtitle": "Color Picker",
       "keywords": ["color", "colour", "eyedropper", "hex"], "typeLabel": "Command", "glyph": "\u{f1fb}", "glyphFont": "",
       "run": ["local": "pick-color"], "arguments": [], "rootSearch": ["when": "always"]],
      ["id": "builtin:notes", "type": "command", "kind": "builtin", "title": "Notes", "subtitle": "OmaCast Notes",
       "keywords": ["note", "notes", "floating", "scratch", "sticky", "notepad", "write"], "typeLabel": "Command", "glyph": "\u{f249}", "glyphFont": "",
       "run": ["local": "notes"], "arguments": [], "rootSearch": ["when": "always"]],
      ["id": "builtin:notes-new", "type": "command", "kind": "builtin", "title": "New Note", "subtitle": "OmaCast Notes",
       "keywords": ["note", "notes", "create", "write", "jot"], "typeLabel": "Command", "glyph": "\u{f067}", "glyphFont": "",
       "run": ["local": "notes-new"], "arguments": [], "rootSearch": ["when": "always"]],
      ["id": "builtin:notes-search", "type": "command", "kind": "builtin", "title": "Search Notes", "subtitle": "OmaCast Notes",
       "keywords": ["note", "notes", "find", "browse"], "typeLabel": "Command", "glyph": "\u{f002}", "glyphFont": "",
       "run": ["local": "notes-search"], "arguments": [], "rootSearch": ["when": "always"]],
    ] as [JSON]
    list += Catalog.commands()
    let apps = Catalog.apps()
    appPaths = Dictionary(apps.map { ($0.id, $0.url) }, uniquingKeysWith: { a, _ in a })
    for a in apps {
      if var c = call("RootSearch", "appCandidate", [["id": a.id, "name": a.name, "keywords": a.keywords]]) as? JSON {
        c["subtitle"] = ""
        list.append(c)
      }
    }
    candidates = list
  }

  private func ctx(filter: String, calc: Any? = nil) -> JSON {
    var c: JSON = ["nowMs": Date().timeIntervalSince1970 * 1000, "commands": commands.value,
                   "frecency": frecency.value, "filter": filter, "sensitivity": "medium"]
    if let calc { c["calculation"] = calc }
    return c
  }

  // MARK: currency rates (open.er-api.com: daily, keyless, ~166 currencies) cached in rates.json

  let rates = Store<[String: Any]>("rates.json", [:])
  /// Bare foreign amounts ("25$") convert to this. `defaults write local.omacast homeCurrency NPR`
  /// overrides it; otherwise it follows the Mac's region (System Settings → General → Language & Region).
  var homeCurrency: String {
    if let c = UserDefaults.standard.string(forKey: "homeCurrency"), c.count == 3 { return c.uppercased() }
    return Locale.current.currency?.identifier ?? "USD"
  }
  private var fetching = false

  func refreshRates() {
    let fetched = rates.value["fetchedAt"] as? Double ?? 0
    guard !fetching, Date().timeIntervalSince1970 - fetched > 6 * 3600 else { return }
    fetching = true
    URLSession.shared.dataTask(with: URL(string: "https://open.er-api.com/v6/latest/USD")!) { d, _, _ in
      defer { self.fetching = false }
      guard let d, let j = try? JSONSerialization.jsonObject(with: d) as? JSON, j["result"] as? String == "success",
            let r = j["rates"] as? [String: Double] else { return }
      DispatchQueue.main.async {
        self.rates.value = ["base": "USD", "date": j["time_last_update_utc"] as? String ?? "", "rates": r,
                            "fetchedAt": Date().timeIntervalSince1970]
        self.rates.save()
      }
    }.resume()
  }

  private func evaluate(_ q: String) -> JSON? {
    var env: JSON = ["nowMs": Date().timeIntervalSince1970 * 1000, "localOffset": TimeZone.current.secondsFromGMT() / 60,
                     "hour12": true, "workHoursPerDay": 8, "remToPxRate": 16]
    if rates.value["rates"] != nil { env["rates"] = ["base": rates.value["base"] ?? "USD", "date": rates.value["date"] ?? "", "rates": rates.value["rates"]!] }
    return call("Calculator", "evaluate", [q, env]) as? JSON
  }

  func calculate(_ q: String) -> Any? {
    let r = evaluate(q)
    // A bare amount in a foreign currency ("25$", "€10", "500 inr") converts to the home
    // currency, like Raycast converting to your local currency.
    let lower = q.lowercased()
    if !(lower.contains(" in ") || lower.contains(" to ") || lower.contains("→")),
       var conv = evaluate(q + " in " + homeCurrency.lowercased()), conv["kind"] as? String == "currency",
       !((conv["inputCaption"] as? String ?? "").contains("(\(homeCurrency))")) {
      conv["input"] = q
      return conv
    }
    return r
  }

  func rootSections(_ q: String, filter: String) -> [Section] {
    let calc = q.trimmingCharacters(in: .whitespaces).isEmpty ? nil : calculate(q)
    let out = js.objectForKeyedSubscript("RootSearch").objectForKeyedSubscript("rootSections")
      .call(withArguments: [candidates, q, ctx(filter: filter, calc: calc), js.objectForKeyedSubscript("deps")!])
    return sections(out?.toObject())
  }

  func emojiSections(_ q: String, filter: String) -> [Section] {
    var st = emojiState.value; st["filter"] = filter
    return sections(call("Emoji", "sections", [emojiList, q, st]))
  }

  func themeSections(_ q: String) -> [Section] {
    let themes = ThemeList.all().map { ["slug": $0, "name": call("Themes", "displayName", [$0]) as? String ?? $0, "image": ""] }
    return sections(call("Themes", "sections", [themes, ThemeList.current(), q]))
  }

  func clipboardSections(_ q: String, filter: String) -> [Section] {
    sections(call("ClipboardHistory", "sections", [Clipboard.shared.store.value, q, filter, Date().timeIntervalSince1970 * 1000]))
  }

  func historySections(_ q: String) -> [Section] {
    let filter = mod["Calculator"]!.objectForKeyedSubscript("filterHistory")!
    let out = mod["RootSearch"]!.objectForKeyedSubscript("historySections")
      .call(withArguments: [calcHistory.value, q, Date().timeIntervalSince1970 * 1000, filter])
    return sections(out?.toObject())
  }

  private func sections(_ raw: Any?) -> [Section] {
    (raw as? [JSON] ?? []).map { s in
      Section(id: s["id"] as? String ?? "", title: s["title"] as? String ?? "",
              rows: (s["rows"] as? [JSON] ?? []).compactMap { ($0["candidate"] as? JSON).map(Row.init) })
    }
  }

  func actions(for row: Row) -> [Action] {
    var raw: [JSON]
    switch row.kind {
    case "emoji":
      raw = call("Emoji", "actionsFor", [row.c, emojiState.value["tone"] ?? "none"]) as? [JSON] ?? []
    case "clipboard":
      guard let e = Clipboard.shared.entry(row.id) else { return [] }
      raw = call("ClipboardHistory", "actionsFor", [e, NSWorkspace.shared.frontmostApplication?.localizedName ?? ""]) as? [JSON] ?? []
    case "theme":
      raw = [["id": "open", "title": row.checked ? "Reapply Theme" : "Apply Theme", "shortcut": "↵", "section": "primary", "icon": ""]]
    default:
      raw = call("RootSearch", "actionsFor", [row.c]) as? [JSON] ?? []
    }
    return raw.compactMap { a in
      let id = a["id"] as? String ?? ""
      if id == "open-in-omarchy-menu" { return nil }
      var title = a["title"] as? String ?? ""
      if id == "copy-id" { title = "Copy Bundle Identifier" }
      return Action(id: id, title: title, shortcut: a["shortcut"] as? String ?? "", section: a["section"] as? String ?? "", icon: a["icon"] as? String ?? "")
    }
  }

  func about(_ row: Row) -> [(String, String)] {
    let rows = call("RootSearch", "aboutFor", [row.c, Date().timeIntervalSince1970 * 1000]) as? [JSON] ?? []
    return rows.map { ($0["label"] as? String ?? "", ($0["value"] as? String ?? "").replacingOccurrences(of: ".desktop", with: "")) }
  }

  func confirmation(_ row: Row, action: String) -> JSON? {
    let r = call("RootSearch", "confirmationFor", [row.id, action])
    return r as? JSON
  }

  // MARK: state changes

  func recordVisit(_ id: String, term: String) {
    let prior = frecency.value[id] ?? NSNull()
    if let next = call("Frecency", "recordVisit", [prior, Date().timeIntervalSince1970 * 1000, term]) { frecency.value[id] = next }
    frecency.save()
  }

  func setting(_ id: String, _ key: String, _ value: Any?) {
    var s = commands.value[id] as? JSON ?? [:]
    s[key] = value
    commands.value[id] = s.isEmpty ? nil : s
    commands.save()
  }

  func favorites(_ id: String, _ action: String) {
    guard let order = call("RootSearch", "reorderFavorites", [commands.value, id, action]) as? JSON else { return }
    for (k, v) in order { setting(k, "favoriteOrder", v is NSNull ? nil : v) }
  }

  func resetRanking(_ id: String) { frecency.value[id] = nil; frecency.save() }

  func saveCalculation(_ row: Row) {
    let entry: JSON = ["id": UUID().uuidString, "query": row.s("calcInput"), "result": row.s("calcResult"),
                       "createdAt": Date().timeIntervalSince1970 * 1000]
    var list = calcHistory.value.filter { (($0 as? JSON)?["query"] as? String) != row.s("calcInput") }
    list.insert(entry, at: 0)
    calcHistory.value = Array(list.prefix(200)); calcHistory.save()
  }

  func useEmoji(_ symbol: String) {
    var recent = emojiState.value["recent"] as? [String] ?? []
    recent.removeAll { $0 == symbol }; recent.insert(symbol, at: 0)
    emojiState.value["recent"] = Array(recent.prefix(32)); emojiState.save()
  }

  func toggleEmojiPin(_ symbol: String) {
    var pinned = emojiState.value["pinned"] as? [String] ?? []
    if pinned.contains(symbol) { pinned.removeAll { $0 == symbol } } else { pinned.append(symbol) }
    emojiState.value["pinned"] = pinned; emojiState.save()
  }

  func pushHistory(_ q: String) {
    let t = q.trimmingCharacters(in: .whitespaces)
    guard !t.isEmpty else { return }
    var h = rootHistory.value.compactMap { $0 as? String }.filter { $0 != t }
    h.insert(t, at: 0)
    rootHistory.value = Array(h.prefix(50)); rootHistory.save()
  }
  var history: [String] { rootHistory.value.compactMap { $0 as? String } }

  func fallbackURL(_ row: Row, query: String) -> URL? {
    if let s = call("RootSearch", "fallbackUrl", [row.c, query]) as? String { return URL(string: s) }
    return nil
  }
  func fillArguments(_ template: String, _ values: [String: String]) -> String {
    call("RootSearch", "fillArguments", [template, values]) as? String ?? template
  }
}

// MARK: - Themes from ~/.config/themes (the `theme` command)

enum ThemeList {
  static func all() -> [String] {
    let dir = Paths.home.appendingPathComponent(".config/themes")
    return ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
      .filter { FileManager.default.fileExists(atPath: dir.appendingPathComponent("\($0)/colors.toml").path) }.sorted()
  }
  static func current() -> String {
    (try? String(contentsOf: Paths.home.appendingPathComponent(".local/state/theme/current"), encoding: .utf8))?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  }
  static func preview(_ slug: String) -> URL { Paths.home.appendingPathComponent(".config/themes/\(slug)/preview.png") }
}
