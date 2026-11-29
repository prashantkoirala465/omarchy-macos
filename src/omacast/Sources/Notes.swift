import Combine
import AppKit
import SwiftUI

// OmaCast Notes — Raycast Notes for omacast: a floating notes window drawn in the launcher's own
// style (theme colours, 2px foreground border, JetBrains Mono). Any number of notes, each saved
// as Markdown in ~/.local/share/omacast/notes/ as you type.
//
//   ⌘N new note   ⌘P browse/search notes   ⌘⌫ delete note   ⌘[ / ⌘] previous / next note
//   Esc hide (or leave the browser)   ⌘W hide

struct Note: Identifiable, Equatable {
  let id: String
  var text: String
  var modified: Date
  var title: String {
    let line = text.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? ""
    let t = line.trimmingCharacters(in: CharacterSet(charactersIn: "# ").union(.whitespaces))
    return t.isEmpty ? "Untitled" : t
  }
  var preview: String {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: true).dropFirst()
    return lines.joined(separator: " ").trimmingCharacters(in: .whitespaces)
  }
}

final class NotesStore: ObservableObject {
  static let shared = NotesStore()
  let dir = Paths.data.appendingPathComponent("notes")
  @Published var notes: [Note] = []
  @Published var currentID = ""
  @Published var browsing = false
  @Published var query = ""
  @Published var sel = 0
  @Published var confirmDelete = false
  @Published var caretOn = true
  @Published var focusTick = 0
  private var pending: DispatchWorkItem?

  init() {
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    // carry over the old single floating note
    let old = Paths.data.appendingPathComponent("note.md")
    if let t = try? String(contentsOf: old, encoding: .utf8) {
      if !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        try? t.write(to: dir.appendingPathComponent(UUID().uuidString + ".md"), atomically: true, encoding: .utf8)
      }
      try? FileManager.default.removeItem(at: old)
    }
    load()
    if notes.isEmpty { newNote() } else { currentID = notes[0].id }
  }

  func load() {
    let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    notes = files.filter { $0.pathExtension == "md" }.compactMap { u in
      guard let t = try? String(contentsOf: u, encoding: .utf8) else { return nil }
      let d = (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
      return Note(id: u.deletingPathExtension().lastPathComponent, text: t, modified: d)
    }.sorted { $0.modified > $1.modified }
  }

  var current: Note? { notes.first { $0.id == currentID } }
  var index: Int? { notes.firstIndex { $0.id == currentID } }

  var filtered: [Note] {
    let q = query.trimmingCharacters(in: .whitespaces).lowercased()
    return q.isEmpty ? notes : notes.filter { $0.text.lowercased().contains(q) }
  }

  func url(_ id: String) -> URL { dir.appendingPathComponent(id + ".md") }

  func update(_ text: String) {
    guard let i = index, notes[i].text != text else { return }
    notes[i].text = text
    notes[i].modified = Date()
    let id = notes[i].id
    pending?.cancel()
    let w = DispatchWorkItem { [weak self] in self?.save(id) }
    pending = w
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: w)
  }

  func save(_ id: String? = nil) {
    pending?.cancel(); pending = nil
    guard let n = notes.first(where: { $0.id == (id ?? currentID) }) else { return }
    try? n.text.write(to: url(n.id), atomically: true, encoding: .utf8)
  }

  /// Empty notes aren't kept when you move away from them (as in Raycast).
  private func dropIfEmpty(_ id: String) {
    guard let n = notes.first(where: { $0.id == id }), n.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          notes.count > 1 else { return }
    notes.removeAll { $0.id == id }
    try? FileManager.default.removeItem(at: url(id))
  }

  func open(_ id: String) {
    save()
    let old = currentID
    currentID = id
    if old != id { dropIfEmpty(old) }
    browsing = false; query = ""; confirmDelete = false
    focusTick += 1
  }

  func newNote() {
    if let c = current, c.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      browsing = false; focusTick += 1; return   // already on a blank note
    }
    save()
    let n = Note(id: UUID().uuidString, text: "", modified: Date())
    notes.insert(n, at: 0)
    try? "".write(to: url(n.id), atomically: true, encoding: .utf8)
    open(n.id)
  }

  func delete(_ id: String) {
    try? FileManager.default.removeItem(at: url(id))
    let i = notes.firstIndex { $0.id == id } ?? 0
    notes.removeAll { $0.id == id }
    confirmDelete = false
    if notes.isEmpty { newNote(); return }
    if currentID == id { currentID = notes[min(i, notes.count - 1)].id; focusTick += 1 }
    sel = min(sel, max(0, filtered.count - 1))
  }

  func step(_ d: Int) {
    guard let i = index, !notes.isEmpty else { return }
    open(notes[(i + d + notes.count) % notes.count].id)
  }

  func browse() {
    save()
    browsing.toggle()
    query = ""; confirmDelete = false
    sel = browsing ? (filtered.firstIndex { $0.id == currentID } ?? 0) : 0
    if !browsing { focusTick += 1 }
  }

  /// Keys for the window; true = handled.
  func handle(_ e: NSEvent) -> Bool {
    let cmd = e.modifierFlags.contains(.command)
    let key = e.charactersIgnoringModifiers?.lowercased() ?? ""
    if cmd {
      switch key {
      case "n": newNote(); return true
      case "p": browse(); return true
      case "w": NotesWindow.hide(); return true
      case "[": step(1); return true
      case "]": step(-1); return true
      case "\u{7f}":
        if browsing { if let n = filtered[safe: sel] { confirmDelete ? delete(n.id) : (confirmDelete = true) } }
        else if let c = current { delete(c.id) }
        return true
      default: break
      }
    }
    if e.keyCode == 53 {   // Esc
      if confirmDelete { confirmDelete = false } else if browsing { browse() } else { NotesWindow.hide() }
      return true
    }
    guard browsing else { return false }
    switch e.keyCode {
    case 125: sel = min(sel + 1, max(0, filtered.count - 1)); confirmDelete = false; return true
    case 126: sel = max(sel - 1, 0); confirmDelete = false; return true
    case 36, 76: if let n = filtered[safe: sel] { open(n.id) }; return true
    case 51: if !query.isEmpty { query.removeLast(); sel = 0 }; return true
    default:
      if !cmd, let c = e.characters, !c.isEmpty, c.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) {
        query += c; sel = 0; confirmDelete = false
      }
      return true
    }
  }
}

extension Array {
  subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

func relativeDate(_ d: Date) -> String {
  let s = Int(Date().timeIntervalSince(d))
  if s < 60 { return "Just now" }
  if s < 3600 { return "\(s / 60)m ago" }
  if s < 86400 { return "\(s / 3600)h ago" }
  if s < 172800 { return "Yesterday" }
  let f = DateFormatter(); f.dateFormat = "MMM d"
  return f.string(from: d)
}

// MARK: - Window

final class NotesPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
}

enum NotesWindow {
  static var panel: NotesPanel?
  static var monitor: Any?

  static func toggle() { panel?.isVisible == true && panel?.isKeyWindow == true ? hide() : show() }

  static func show(browse: Bool = false, new: Bool = false) {
    let s = NotesStore.shared
    let p = panel ?? make()
    panel = p
    if new { s.newNote() }
    if browse && !s.browsing { s.browse() }
    p.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    s.focusTick += 1
  }

  static func hide() {
    NotesStore.shared.save()
    panel?.orderOut(nil)
  }

  private static func make() -> NotesPanel {
    let p = NotesPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 460),
                       styleMask: [.borderless, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
    p.isOpaque = false
    p.backgroundColor = .clear
    p.hasShadow = true
    p.level = .floating
    p.isMovableByWindowBackground = true
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    p.isReleasedWhenClosed = false
    p.minSize = NSSize(width: 300, height: 240)
    p.contentView = NSHostingView(rootView: NotesView())
    if !p.setFrameUsingName("OmaCastNotes"), let v = NSScreen.main?.visibleFrame {
      p.setFrame(NSRect(x: v.maxX - 440, y: v.minY + 20, width: 420, height: 460), display: false)
    }
    p.setFrameAutosaveName("OmaCastNotes")
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
      guard e.window === panel else { return e }
      return NotesStore.shared.handle(e) ? nil : e
    }
    return p
  }
}

// MARK: - Views

struct NotesView: View {
  @ObservedObject var s = NotesStore.shared
  @ObservedObject var m = Model.shared   // themeTick: recolour on `theme set`
  private let blink = Timer.publish(every: 0.53, on: .main, in: .common).autoconnect()

  var body: some View {
    let _ = m.themeTick
    VStack(spacing: 0) {
      header
      Rectangle().fill(L.fg.opacity(0.12)).frame(height: 1)
      if s.browsing { browser } else { NoteEditor(s: s).padding(.horizontal, 6).padding(.vertical, 4) }
      Rectangle().fill(L.fg.opacity(0.12)).frame(height: 1)
      footer
    }
    .background(L.bg)
    .clipShape(RoundedRectangle(cornerRadius: L.radius))
    .overlay(RoundedRectangle(cornerRadius: L.radius).strokeBorder(L.fg, lineWidth: 2))
    .onReceive(blink) { _ in s.caretOn.toggle() }
  }

  var header: some View {
    HStack(spacing: 10) {
      Text(s.browsing ? "\u{F0349}" : "\u{f249}").font(L.font(15)).foregroundStyle(L.accent).frame(width: 22)
      if s.browsing {
        HStack(spacing: 0) {
          if s.query.isEmpty {
            Rectangle().fill(L.accent).frame(width: 2, height: L.title + 2).opacity(s.caretOn ? 1 : 0)
            Text("Search notes…").foregroundStyle(L.fg.opacity(0.4)).padding(.leading, 2)
          } else {
            Text(s.query).foregroundStyle(L.fg)
            Rectangle().fill(L.accent).frame(width: 2, height: L.title + 2).opacity(s.caretOn ? 1 : 0).padding(.leading, 1)
          }
        }
        .font(L.font(L.title))
      } else {
        Text(s.current?.title ?? "Untitled").font(L.font(L.title, .bold)).foregroundStyle(L.fg).lineLimit(1)
      }
      Spacer(minLength: 8)
      HeaderButton(glyph: "\u{F0279}", help: "Browse Notes  ⌘P", active: s.browsing) { s.browse() }
      HeaderButton(glyph: "\u{F0415}", help: "New Note  ⌘N") { s.newNote() }
      HeaderButton(glyph: "\u{F0156}", help: "Hide  Esc") { NotesWindow.hide() }
    }
    .padding(.leading, 16).padding(.trailing, 10)
    .frame(height: 50)
  }

  var browser: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 2) {
          Text("\(s.filtered.count) Note\(s.filtered.count == 1 ? "" : "s")")
            .font(L.font(L.caption, .semibold)).foregroundStyle(L.fg.opacity(0.5))
            .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 4)
          ForEach(Array(s.filtered.enumerated()), id: \.element.id) { i, n in
            NoteRow(n: n, selected: i == s.sel, current: n.id == s.currentID, confirm: i == s.sel && s.confirmDelete)
              .id(n.id)
              .onTapGesture { s.open(n.id) }
              .onHover { if $0 { s.sel = i } }
          }
          if s.filtered.isEmpty {
            Text("No notes match").font(L.font(L.bodySmall)).foregroundStyle(L.fg.opacity(0.5))
              .frame(maxWidth: .infinity).padding(.top, 40)
          }
        }
        .padding(.horizontal, 8).padding(.bottom, 8)
      }
      .onChange(of: s.sel) { v in if let n = s.filtered[safe: v] { proxy.scrollTo(n.id) } }
    }
    .frame(maxHeight: .infinity)
  }

  var footer: some View {
    HStack(spacing: 8) {
      if s.browsing {
        Text(s.confirmDelete ? "Press ⌘⌫ again to delete" : "Notes")
          .foregroundStyle(s.confirmDelete ? L.danger : L.fg.opacity(0.5))
        Spacer()
        Text("Open").foregroundStyle(L.fg); KeyHint(keys: "↵")
        Rectangle().fill(L.fg.opacity(0.2)).frame(width: 1, height: 16)
        Text("Delete").foregroundStyle(L.fg); KeyHint(keys: "⌘ ⌫")
      } else if let n = s.current {
        Text("\(n.text.count) characters · \(relativeDate(n.modified))").foregroundStyle(L.fg.opacity(0.5))
        Spacer()
        Text("Notes").foregroundStyle(L.fg); KeyHint(keys: "⌘ P")
        Rectangle().fill(L.fg.opacity(0.2)).frame(width: 1, height: 16)
        Text("New").foregroundStyle(L.fg); KeyHint(keys: "⌘ N")
      }
    }
    .font(L.font(L.caption))
    .padding(.horizontal, 14)
    .frame(height: 38)
  }
}

struct HeaderButton: View {
  let glyph: String
  var help = ""
  var active = false
  let action: () -> Void
  @ObservedObject private var hover = HoverBox()
  var body: some View {
    Text(glyph).font(L.font(16)).foregroundStyle(active ? L.accent : L.fg.opacity(0.75))
      .frame(width: 28, height: 28)
      .background(RoundedRectangle(cornerRadius: 6).fill(L.fg.opacity(hover.on || active ? 0.1 : 0)))
      .contentShape(Rectangle())
      .onHover { hover.on = $0 }
      .onTapGesture(perform: action)
      .help(help)
  }
}
final class HoverBox: ObservableObject { @Published var on = false }

struct NoteRow: View {
  let n: Note
  let selected: Bool
  let current: Bool
  let confirm: Bool
  var body: some View {
    HStack(spacing: 10) {
      Text("\u{f249}").font(L.font(13)).foregroundStyle(selected ? L.accent : L.fg.opacity(0.6)).frame(width: 18)
      VStack(alignment: .leading, spacing: 2) {
        Text(n.title).font(L.font(L.body, current ? .bold : .regular)).foregroundStyle(selected ? L.accent : L.fg).lineLimit(1)
        if !n.preview.isEmpty {
          Text(n.preview).font(L.font(L.caption)).foregroundStyle(L.fg.opacity(0.5)).lineLimit(1)
        }
      }
      Spacer(minLength: 6)
      Text(confirm ? "Delete?" : relativeDate(n.modified)).font(L.font(L.caption))
        .foregroundStyle(confirm ? L.danger : L.fg.opacity(0.45))
    }
    .padding(.horizontal, 10).frame(height: 46)
    .background(RoundedRectangle(cornerRadius: 8).fill(selected ? L.sel : .clear))
    .contentShape(Rectangle())
  }
}

/// Plain-text NSTextView themed like the launcher: accent caret, theme selection colour.
struct NoteEditor: NSViewRepresentable {
  @ObservedObject var s: NotesStore

  final class Coordinator: NSObject, NSTextViewDelegate {
    let s: NotesStore
    var shownID = ""
    var focusTick = -1
    init(_ s: NotesStore) { self.s = s }
    func textDidChange(_ n: Notification) {
      guard let tv = n.object as? NSTextView else { return }
      s.update(tv.string)
    }
  }
  func makeCoordinator() -> Coordinator { Coordinator(s) }

  func makeNSView(context: Context) -> NSScrollView {
    let sv = NSTextView.scrollableTextView()
    sv.drawsBackground = false
    sv.hasVerticalScroller = true
    sv.scrollerStyle = .overlay
    let tv = sv.documentView as! NSTextView
    tv.delegate = context.coordinator
    tv.isRichText = false
    tv.allowsUndo = true
    tv.drawsBackground = false
    tv.isAutomaticQuoteSubstitutionEnabled = false
    tv.isAutomaticDashSubstitutionEnabled = false
    tv.isAutomaticTextReplacementEnabled = false
    tv.textContainerInset = NSSize(width: 10, height: 12)
    return sv
  }

  func updateNSView(_ sv: NSScrollView, context: Context) {
    let tv = sv.documentView as! NSTextView
    let c = context.coordinator
    let fg = NSColor(L.fg), accent = NSColor(L.accent)
    let font = NSFont(name: L.fontName, size: L.body) ?? .monospacedSystemFont(ofSize: L.body, weight: .regular)
    tv.font = font
    tv.textColor = fg
    tv.insertionPointColor = accent
    tv.selectedTextAttributes = [.backgroundColor: accent.withAlphaComponent(0.3), .foregroundColor: fg]
    tv.typingAttributes = [.font: font, .foregroundColor: fg,
                           .paragraphStyle: { let p = NSMutableParagraphStyle(); p.lineSpacing = 3; return p }()]
    if c.shownID != s.currentID {
      c.shownID = s.currentID
      tv.string = s.current?.text ?? ""
      tv.textStorage?.setAttributes(tv.typingAttributes, range: NSRange(location: 0, length: (tv.string as NSString).length))
      tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
      tv.undoManager?.removeAllActions()
    }
    if c.focusTick != s.focusTick {
      c.focusTick = s.focusTick
      DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
    }
  }
}
