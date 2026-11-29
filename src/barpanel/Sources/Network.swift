import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreWLAN
import SwiftUI

// MARK: - DNS (through ~/.local/bin/omarchy-dns, the macOS take on Omarchy's `omarchy-dns`)

enum DNS {
  static let providers = ["DHCP", "Cloudflare", "Google", "Custom"]
  static var tool: String { FileManager.default.homeDirectoryForCurrentUser.path + "/.local/bin/omarchy-dns" }

  /// Runs omarchy-dns off the main thread; returns (exit status, stdout, stderr).
  static func call(_ args: [String], done: @escaping (Int32, String, String) -> Void) {
    DispatchQueue.global().async {
      let p = Process(), out = Pipe(), err = Pipe()
      p.executableURL = URL(fileURLWithPath: tool)
      p.arguments = args
      p.standardOutput = out; p.standardError = err
      var status: Int32 = 127
      if (try? p.run()) != nil { p.waitUntilExit(); status = p.terminationStatus }
      let o = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
      let e = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
      DispatchQueue.main.async {
        done(status, o.trimmingCharacters(in: .whitespacesAndNewlines), e.trimmingCharacters(in: .whitespacesAndNewlines))
      }
    }
  }
}

extension NetModel {
  var dnsEffective: String { dnsPending ?? dns }

  func loadDns() {
    DNS.call([]) { s, out, _ in if s == 0 { self.dns = out } }
    DNS.call(["servers"]) { s, out, _ in if s == 0 { self.dnsServers = out.split(separator: "\n").joined(separator: " ") } }
  }

  func pickDns(_ p: String) {
    dnsError = nil
    if p == "Custom" {
      customOpen.toggle()
      if customOpen && dns == "Custom" { customText = dnsServers }
      return
    }
    customOpen = false
    setDns([p])
  }

  func applyCustomDns() {
    let servers = customText.split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init)
    guard !servers.isEmpty else { dnsError = "Enter one or more DNS servers"; return }
    setDns(["Custom"] + servers)
  }

  private func setDns(_ args: [String]) {
    dnsPending = args[0]
    DNS.call(args) { s, _, err in
      self.dnsPending = nil
      if s == 0 { self.customOpen = false } else { self.dnsError = err.isEmpty ? "Couldn't change DNS" : err }
      self.loadDns()
    }
  }
}

struct DNSSection: View {
  @ObservedObject var m: NetModel
  var body: some View {
    VStack(alignment: .leading, spacing: px(10)) {
      OSection("DNS PROVIDER")
      HStack(spacing: px(6)) {
        ForEach(DNS.providers, id: \.self) { p in
          OPill(title: p, active: m.dnsEffective == p || (p == "Custom" && m.customOpen), font: 11, padX: 4) { m.pickDns(p) }
            .help(p == "DHCP" ? "Use the DNS servers from your router"
                  : p == "Custom" ? (m.dns == "Custom" ? m.dnsServers : "Set custom DNS servers")
                  : "Set DNS to \(p)")
        }
      }
      if m.customOpen {
        HStack(spacing: px(2)) {
          TextField("1.1.1.1 9.9.9.9", text: $m.customText)
            .textFieldStyle(.plain).font(T.font(12))
            .padding(.horizontal, px(8)).frame(height: px(28))
            .overlay(Rectangle().strokeBorder(T.fg.opacity(0.4), lineWidth: 1))
            .onSubmit { m.applyCustomDns() }
          OIconButton(icon: 0xF012C, help: "Use these servers") { m.applyCustomDns() }
          OIconButton(icon: 0x2715, size: 11, help: "Cancel") { m.customOpen = false; m.dnsError = nil }
        }
      }
      if let e = m.dnsError {
        Text(e).font(T.font(10)).foregroundStyle(T.urgent).lineLimit(2)
      }
    }
  }
}

// MARK: - Wi-Fi share card (Omarchy's wifiqr panel)

final class WifiQR: ObservableObject {
  static let shared = WifiQR()
  @Published var ssid = ""
  @Published var image: CGImage?
  @Published var loading = false
  @Published var error: String?
  @Published var secured = false
  @Published var password: String?
  @Published var showPassword = false
  private var window: NSWindow?
  private var token = 0

  /// `demo` shows a made-up network, for screenshots and development, without touching the keychain.
  func show(demo: Bool = false) {
    token += 1
    let t = token
    image = nil; error = nil; password = nil; showPassword = false; loading = false
    present()

    if demo {
      ssid = "Omarchy Guest"; secured = true; password = "correct-horse-battery"
      image = Self.qr(Self.payload(ssid: ssid, security: "WPA", password: password!))
      return
    }
    guard let iface = WiFi.iface, let name = iface.ssid(), !name.isEmpty else {
      ssid = "Wi-Fi"
      error = WiFi.iface?.ssid() == nil && WiFi.ip != nil
        ? "The network name needs Location access for BarPanel" : "No active Wi-Fi connection"
      return
    }
    ssid = name
    let sec = iface.security()
    switch sec {
    case .none, .OWE, .oweTransition:
      secured = false
      image = Self.qr(Self.payload(ssid: name, security: "nopass", password: ""))
    case .dynamicWEP, .enterprise, .wpaEnterprise, .wpaEnterpriseMixed, .wpa2Enterprise, .wpa3Enterprise:
      secured = false
      error = "Enterprise Wi-Fi cannot be shared with a password QR code"
    default:
      secured = true
      loading = true
      let kind = sec == .WEP ? "WEP" : "WPA"
      // Wi-Fi passwords live in the System keychain; macOS asks to unlock it, as its own Wi-Fi
      // settings do.
      DispatchQueue.global().async {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        p.arguments = ["find-generic-password", "-D", "AirPort network password", "-a", name, "-w",
                       "/Library/Keychains/System.keychain"]
        p.standardOutput = out; p.standardError = FileHandle.nullDevice
        var ok = false
        if (try? p.run()) != nil { p.waitUntilExit(); ok = p.terminationStatus == 0 }
        let pw = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
          .trimmingCharacters(in: .newlines) ?? ""
        DispatchQueue.main.async {
          guard t == self.token, self.window != nil else { return }
          self.loading = false
          if ok && !pw.isEmpty {
            self.password = pw
            self.image = Self.qr(Self.payload(ssid: name, security: kind, password: pw))
          } else {
            self.error = "Couldn't read the Wi-Fi password from the keychain"
          }
        }
      }
    }
  }

  func dismiss() {
    token += 1
    window?.orderOut(nil); window = nil
    password = nil; image = nil
  }

  private func present() {
    if window != nil { return }
    let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
    guard let s = screen else { return }
    let w = KeyOverlay(contentRect: s.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.level = .popUpMenu
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    w.isReleasedWhenClosed = false
    w.onEscape = { [weak self] in self?.dismiss() }
    w.contentView = NSHostingView(rootView: WifiQRCard(m: self))
    w.setFrame(s.frame, display: true)
    NSApp.activate(ignoringOtherApps: true)
    w.makeKeyAndOrderFront(nil)
    window = w
  }

  /// WIFI: payload as in Omarchy's omarchy-network-qr.
  static func payload(ssid: String, security: String, password: String) -> String {
    func esc(_ v: String) -> String {
      var r = ""
      for ch in v { if "\\;,:\"".contains(ch) { r.append("\\") }; r.append(ch) }
      return r
    }
    return "WIFI:T:\(security);S:\(esc(ssid));P:\(esc(password));;"
  }

  static func qr(_ text: String) -> CGImage? {
    let f = CIFilter.qrCodeGenerator()
    f.message = Data(text.utf8)
    f.correctionLevel = "M"
    guard let img = f.outputImage else { return nil }
    return CIContext().createCGImage(img, from: img.extent)
  }
}

final class KeyOverlay: NSWindow {
  var onEscape: (() -> Void)?
  var onReturn: (() -> Void)?
  override var canBecomeKey: Bool { true }
  override func keyDown(with e: NSEvent) {
    switch e.keyCode {
    case 53: onEscape?()
    case 36, 76: onReturn?()
    default: super.keyDown(with: e)
    }
  }
}

struct WifiQRCard: View {
  @ObservedObject var m: WifiQR
  let dimWhite = Color.white.opacity(0.55)
  let urgent = Color(red: 1, green: 0.42, blue: 0.42)
  var body: some View {
    ZStack {
      Color.black.opacity(0.78).contentShape(Rectangle()).onTapGesture { m.dismiss() }
      VStack(spacing: 16) {
        Text(m.ssid.uppercased())
          .font(T.font(11, .bold)).tracking(2).foregroundStyle(dimWhite)
          .lineLimit(1).frame(maxWidth: 320)
        if let img = m.image {
          // the generator adds a 1-module border; pad to the spec's 4-module quiet zone
          let module = max(4, (240 / CGFloat(img.width)).rounded(.down))
          Image(decorative: img, scale: 1).interpolation(.none).resizable()
            .frame(width: CGFloat(img.width) * module, height: CGFloat(img.height) * module)
            .padding(module * 3)
            .background(RoundedRectangle(cornerRadius: 6).fill(.white))
        }
        if m.loading {
          Text("Waiting for the keychain…").font(T.font(12)).foregroundStyle(dimWhite)
        }
        if let e = m.error {
          Text(e).font(T.font(12)).foregroundStyle(urgent).multilineTextAlignment(.center).frame(maxWidth: 320)
        }
        if m.image != nil {
          Text("Scan to join").font(T.font(12)).foregroundStyle(dimWhite)
          if m.secured, let pw = m.password {
            Text(m.showPassword ? pw : "Show password")
              .font(T.font(12)).foregroundStyle(.white).opacity(m.showPassword ? 1 : 0.6)
              .multilineTextAlignment(.center).frame(maxWidth: 320)
              .textSelection(.enabled)
              .onTapGesture { m.showPassword.toggle() }
              .onHover { $0 ? NSCursor.pointingHand.push() : NSCursor.pop() }
          }
        }
      }
      .contentShape(Rectangle()).onTapGesture {}
    }
    .ignoresSafeArea()
  }
}
