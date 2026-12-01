import AppKit
import Carbon.HIToolbox
import SwiftUI

// omacast for macOS: an always-loaded launcher panel, toggled by ⌘Space (global hotkey) or
// `omacast toggle` (DistributedNotification "local.omacast.command").

let note = Notification.Name("local.omacast.command")
let args = CommandLine.arguments.dropFirst()
if let cmd = args.first {
  let object = cmd == "query" ? "query " + args.dropFirst().joined(separator: " ") : cmd
  DistributedNotificationCenter.default().postNotificationName(note, object: object, userInfo: nil, deliverImmediately: true)
  exit(0)
}

final class LauncherPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  var panel: LauncherPanel!
  var hotKey: EventHotKeyRef?
  var hiddenAt = Date.distantPast
  let model = Model.shared

  func applicationDidFinishLaunching(_ n: Notification) {
    panel = LauncherPanel(contentRect: NSRect(x: 0, y: 0, width: L.width, height: L.height),
                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .popUpMenu
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.delegate = self
    let host = NSHostingView(rootView: LauncherView())
    host.frame = NSRect(x: 0, y: 0, width: L.width, height: L.height)
    panel.contentView = host
    model.onClose = { [weak self] in self?.hide() }

    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let self, e.window === self.panel else { return e }
      return self.model.handle(e) ? nil : e
    }
    DistributedNotificationCenter.default().addObserver(forName: note, object: nil, queue: .main) { [weak self] n in
      // `omacast query <text>`: open with that search typed (scripts, demos, screenshots)
      if let c = n.object as? String, c.hasPrefix("query ") {
        self?.show(); self?.model.setQuery(String(c.dropFirst(6))); return
      }
      switch n.object as? String {
      case "toggle": self?.toggle()
      case "show": self?.show()
      case "hide": self?.hide()
      case "emoji": self?.show(); self?.model.push(.emoji)
      case "theme": self?.show(); self?.model.push(.theme)
      case "clipboard": self?.show(); self?.model.push(.clipboard)
      case "note", "notes": NotesWindow.toggle()
      case "new-note": NotesWindow.show(new: true)
      case "search-notes": NotesWindow.show(browse: true)
      case "pick-color": ColorPicker.pick()
      case "quit": NSApp.terminate(nil)
      case "theme-changed":   // sent by `theme set`: recolour live, refresh the theme list's ✓
        Palette.shared.reload(); self?.model.themeTick += 1
        if self?.panel.isVisible == true { self?.model.refresh(keepSelection: true) }
      case let c? where c.hasPrefix("query:"): self?.show(); self?.model.setQuery(String(c.dropFirst(6)))
      default: break
      }
    }
    registerHotKey()
    _ = Engine.shared   // load the JS core and app list now, so the first open is instant
    Clipboard.shared.start()
  }

  func registerHotKey() {
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), { _, _, ctx in
      let me = Unmanaged<AppDelegate>.fromOpaque(ctx!).takeUnretainedValue()
      DispatchQueue.main.async { me.toggle() }
      return noErr
    }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    let id = EventHotKeyID(signature: OSType(0x6F6D6163), id: 1)   // 'omac'
    let st = RegisterEventHotKey(UInt32(kVK_Space), UInt32(cmdKey), id, GetApplicationEventTarget(), 0, &hotKey)
    if st != noErr { NSLog("omacast: ⌘Space is taken by another app (\(st)); use `omacast toggle`") }
  }

  func toggle() { panel.isVisible ? hide() : show() }

  func show() {
    if Date().timeIntervalSince(hiddenAt) > 90 { model.resetToRoot() }   // popToRootTimeout
    model.open()
    let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main!
    let f = screen.frame
    let top = f.maxY - max(10, min(f.height / 4, f.height - L.height - 10))
    panel.setFrame(NSRect(x: f.midX - L.width / 2, y: top - L.height, width: L.width, height: L.height), display: true)
    panel.alphaValue = 1
    panel.makeKeyAndOrderFront(nil)
  }

  func hide() {
    guard panel.isVisible else { return }
    hiddenAt = Date()
    model.closePopups(); model.alert = nil
    panel.orderOut(nil)
  }

  func windowDidResignKey(_ n: Notification) { hide() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
