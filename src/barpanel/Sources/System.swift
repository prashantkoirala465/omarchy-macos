import AppKit
import CoreAudio
import AudioToolbox
import CoreWLAN
import IOBluetooth
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

// MARK: - Shell helpers

@discardableResult
func run(_ path: String, _ args: [String]) -> String {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: path)
  p.arguments = args
  var env = ProcessInfo.processInfo.environment
  env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:" + (env["PATH"] ?? "")
  p.environment = env
  let out = Pipe()
  p.standardOutput = out
  p.standardError = FileHandle.nullDevice
  do { try p.run() } catch { return "" }
  let data = out.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit()
  return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
}
func sh(_ cmd: String) { DispatchQueue.global().async { run("/bin/sh", ["-c", cmd]) } }
func bar(_ args: [String]) { DispatchQueue.global().async { run("/opt/homebrew/bin/sketchybar", args) } }
func openTerminal(_ cmd: String) {
  sh("open -na Alacritty --args -e /bin/zsh -lc \(shellQuote(cmd + "; echo; echo 'Press enter to close'; read"))")
}
func shellQuote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
func appleScript(_ src: String) {
  DispatchQueue.global().async {
    var err: NSDictionary?
    NSAppleScript(source: src)?.executeAndReturnError(&err)
  }
}

// MARK: - Night Shift / appearance / brightness / stay awake

enum Display {
  static var nightShift: Bool {
    var on: ObjCBool = false; var s: Float = 0
    _ = NSGetStatus(&on, &s)
    return on.boolValue
  }
  static var nightShiftAvailable: Bool { var on: ObjCBool = false; var s: Float = 0; return NSGetStatus(&on, &s) }
  static func setNightShift(_ on: Bool) { _ = NSSetEnabled(on) }
  static var warmth: Double { var on: ObjCBool = false; var s: Float = 0; _ = NSGetStatus(&on, &s); return Double(s) }
  static func setWarmth(_ v: Double) { _ = NSSetStrength(Float(v)) }

  static var darkMode: Bool { UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" }
  static func setDarkMode(_ on: Bool) {
    appleScript("tell application \"System Events\" to tell appearance preferences to set dark mode to \(on)")
  }

  private static let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
  private typealias GetB = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
  private typealias SetB = @convention(c) (CGDirectDisplayID, Float) -> Int32
  static var brightness: Double? {
    guard let s = dlsym(ds, "DisplayServicesGetBrightness") else { return nil }
    var b: Float = 0
    return unsafeBitCast(s, to: GetB.self)(CGMainDisplayID(), &b) == 0 ? Double(b) : nil
  }
  static func setBrightness(_ v: Double) {
    guard let s = dlsym(ds, "DisplayServicesSetBrightness") else { return }
    _ = unsafeBitCast(s, to: SetB.self)(CGMainDisplayID(), Float(max(0, min(1, v))))
  }

  static func lockScreen() {
    if let h = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_NOW),
       let s = dlsym(h, "SACLockScreenImmediate") {
      typealias F = @convention(c) () -> Int32
      _ = unsafeBitCast(s, to: F.self)()
    } else { sh("pmset displaysleepnow") }
  }
}

final class StayAwake {
  static let shared = StayAwake()
  private var id: IOPMAssertionID = 0
  var isOn: Bool { id != 0 }
  func set(_ on: Bool) {
    if on, id == 0 {
      IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                  IOPMAssertionLevel(kIOPMAssertionLevelOn), "Stay awake (barpanel)" as CFString, &id)
    } else if !on, id != 0 {
      IOPMAssertionRelease(id); id = 0
    }
  }
}

// MARK: - Audio (CoreAudio)

struct AudioDevice: Identifiable, Hashable { let id: AudioDeviceID; let name: String; let transport: UInt32 }

enum Audio {
  private static func addr(_ sel: AudioObjectPropertySelector,
                           _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                           _ el: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: sel, mScope: scope, mElement: el)
  }
  static func devices(input: Bool) -> [AudioDevice] {
    var a = addr(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &ids)
    let scope = input ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput
    return ids.compactMap { id in
      var sa = addr(kAudioDevicePropertyStreams, scope)
      var ss: UInt32 = 0
      AudioObjectGetPropertyDataSize(id, &sa, 0, nil, &ss)
      guard ss > 0 else { return nil }
      var na = addr(kAudioObjectPropertyName)
      var name: Unmanaged<CFString>?
      var ns = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
      AudioObjectGetPropertyData(id, &na, 0, nil, &ns, &name)
      var ta = addr(kAudioDevicePropertyTransportType)
      var t: UInt32 = 0; var ts = UInt32(4)
      AudioObjectGetPropertyData(id, &ta, 0, nil, &ts, &t)
      return AudioDevice(id: id, name: (name?.takeUnretainedValue() as String?) ?? "Unknown", transport: t)
    }
  }
  static func defaultDevice(input: Bool) -> AudioDeviceID {
    var a = addr(input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice)
    var id: AudioDeviceID = 0; var s = UInt32(MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &s, &id)
    return id
  }
  static func setDefault(_ id: AudioDeviceID, input: Bool) {
    var a = addr(input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice)
    var v = id
    AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &v)
  }
  private static func elements(_ id: AudioDeviceID, _ scope: AudioObjectPropertyScope) -> [UInt32] {
    var a = addr(kAudioDevicePropertyVolumeScalar, scope, kAudioObjectPropertyElementMain)
    if AudioObjectHasProperty(id, &a) { return [kAudioObjectPropertyElementMain] }
    return [1, 2].filter { var b = addr(kAudioDevicePropertyVolumeScalar, scope, $0); return AudioObjectHasProperty(id, &b) }
  }
  static func volume(input: Bool) -> Double {
    let id = defaultDevice(input: input)
    let scope = input ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput
    let els = elements(id, scope)
    guard !els.isEmpty else { return 0 }
    let vals: [Float32] = els.map { el in
      var a = addr(kAudioDevicePropertyVolumeScalar, scope, el)
      var v: Float32 = 0; var s = UInt32(4)
      AudioObjectGetPropertyData(id, &a, 0, nil, &s, &v)
      return v
    }
    return Double(vals.reduce(0, +) / Float32(vals.count))
  }
  static func setVolume(_ v: Double, input: Bool) {
    let id = defaultDevice(input: input)
    let scope = input ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput
    for el in elements(id, scope) {
      var a = addr(kAudioDevicePropertyVolumeScalar, scope, el)
      var f = Float32(max(0, min(1, v)))
      AudioObjectSetPropertyData(id, &a, 0, nil, 4, &f)
    }
    if !input, v > 0, muted { setMuted(false) }
  }
  static var muted: Bool {
    let id = defaultDevice(input: false)
    var a = addr(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput)
    var m: UInt32 = 0; var s = UInt32(4)
    AudioObjectGetPropertyData(id, &a, 0, nil, &s, &m)
    return m != 0
  }
  static func setMuted(_ on: Bool) {
    let id = defaultDevice(input: false)
    var a = addr(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput)
    var m: UInt32 = on ? 1 : 0
    AudioObjectSetPropertyData(id, &a, 0, nil, 4, &m)
  }
  static func levelName(_ v: Double, muted: Bool) -> String {
    if muted || v <= 0.001 { return "Silence" }
    switch v {
    case ..<0.2: return "Whisper"
    case ..<0.4: return "Easy listening"
    case ..<0.6: return "Comfortable"
    case ..<0.8: return "Lively"
    case ..<0.95: return "Party mode"
    default: return "Cranked up"
    }
  }
}

// MARK: - Demo mode (screenshots)
//
// `barpanel demo on` makes the panels show sample data instead of things that identify you or
// your neighbours: made-up Wi-Fi networks and IP, device names without their owner's name
// ("Someone's AirPods" → "AirPods"), and a sample city's weather. `barpanel demo off` ends it.
enum Demo {
  static let flag = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/barpanel/demo")
  static var on: Bool { FileManager.default.fileExists(atPath: flag.path) }
  static func name(_ n: String) -> String {
    on ? n.replacingOccurrences(of: #"^.+['’]s\s+"#, with: "", options: .regularExpression) : n
  }
  static let ssid = "Home"
  static let networks: [NetInfo] = [
    NetInfo(ssid: "Home", rssiValue: -46, secure: true, enterprise: false),
    NetInfo(ssid: "Studio 5G", rssiValue: -58, secure: true, enterprise: false),
    NetInfo(ssid: "Café Guest", rssiValue: -66, secure: false, enterprise: false),
    NetInfo(ssid: "Office", rssiValue: -72, secure: true, enterprise: true),
    NetInfo(ssid: "Library", rssiValue: -81, secure: true, enterprise: false),
  ]
  static let known: Set<String> = ["Home", "Studio 5G"]
}

/// One network in the Wi-Fi list (from a CoreWLAN scan, or Demo).
struct NetInfo: Hashable { let ssid: String?; let rssiValue: Int; let secure: Bool; let enterprise: Bool }

// MARK: - Wi-Fi

enum WiFi {
  static var iface: CWInterface? { CWWiFiClient.shared().interface() }
  static var powerOn: Bool { iface?.powerOn() ?? false }
  static func setPower(_ on: Bool) { try? iface?.setPower(on) }
  static var ssid: String? { iface?.ssid() }
  static var rssi: Int { iface?.rssiValue() ?? 0 }
  static var ip: String? {
    var addr: String?
    var ifaddr: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ifaddr) == 0 else { return nil }
    var p = ifaddr
    while let cur = p {
      let i = cur.pointee
      if String(cString: i.ifa_name) == "en0", i.ifa_addr.pointee.sa_family == UInt8(AF_INET) {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        getnameinfo(i.ifa_addr, socklen_t(i.ifa_addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
        addr = String(cString: host)
      }
      p = i.ifa_next
    }
    freeifaddrs(ifaddr)
    return addr
  }
  static var router: String? {
    let out = run("/sbin/route", ["-n", "get", "default"])
    return out.split(separator: "\n").first { $0.contains("gateway:") }?
      .split(separator: ":").last.map { $0.trimmingCharacters(in: .whitespaces) }
  }
  static func scan() -> [(ssid: String, rssi: Int, secure: Bool)] {
    guard let nets = try? iface?.scanForNetworks(withSSID: nil) else { return [] }
    var best: [String: (Int, Bool)] = [:]
    for n in nets {
      guard let s = n.ssid, !s.isEmpty else { continue }
      let secure = !n.supportsSecurity(.none)
      if (best[s]?.0 ?? -999) < n.rssiValue { best[s] = (n.rssiValue, secure) }
    }
    return best.map { ($0.key, $0.value.0, $0.value.1) }.sorted { $0.rssi > $1.rssi }
  }
  static func glyph(rssi: Int, on: Bool) -> UInt32 {
    if !on { return 0xF092E }
    switch rssi {
    case -55...0: return 0xF0928
    case -67 ..< -55: return 0xF0925
    case -78 ..< -67: return 0xF0922
    default: return 0xF091F
    }
  }
}

// MARK: - Bluetooth

@_silgen_name("IOBluetoothPreferenceGetControllerPowerState") func btGetPower() -> Int32
@_silgen_name("IOBluetoothPreferenceSetControllerPowerState") func btSetPower(_ s: Int32)

enum Bluetooth {
  static var powerOn: Bool { btGetPower() != 0 }
  static func setPower(_ on: Bool) { btSetPower(on ? 1 : 0) }
  static var paired: [IOBluetoothDevice] { (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? [] }
  static func glyph(_ d: IOBluetoothDevice) -> UInt32 {
    switch d.deviceClassMajor {
    case UInt32(kBluetoothDeviceClassMajorAudio): return 0xF02CB      // headphones
    case UInt32(kBluetoothDeviceClassMajorPeripheral): return 0xF030C // keyboard/mouse
    case UInt32(kBluetoothDeviceClassMajorPhone): return 0xF011C      // cellphone
    default: return 0xF00AF
    }
  }
}

// MARK: - Battery (IOKit AppleSmartBattery)

struct BatteryInfo {
  var present = false
  var percent = 0
  var charging = false
  var external = false
  var fullyCharged = false
  var minutesLeft: Int? = nil      // to empty or to full
  var cycles = 0
  var health: Double? = nil        // raw max / design
  var designmAh = 0, maxmAh = 0
  var watts: Double? = nil
  var tempC: Double? = nil
  var lowPower = false
  var voltage: Double? = nil

  static func read() -> BatteryInfo {
    var b = BatteryInfo()
    let svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
    guard svc != 0 else { return b }
    defer { IOObjectRelease(svc) }
    var props: Unmanaged<CFMutableDictionary>?
    guard IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
          let d = props?.takeRetainedValue() as? [String: Any] else { return b }
    b.present = (d["BatteryInstalled"] as? Bool) ?? true
    b.percent = (d["CurrentCapacity"] as? Int) ?? 0
    b.charging = (d["IsCharging"] as? Bool) ?? false
    b.external = (d["ExternalConnected"] as? Bool) ?? false
    b.fullyCharged = (d["FullyCharged"] as? Bool) ?? false
    b.cycles = (d["CycleCount"] as? Int) ?? 0
    b.designmAh = (d["DesignCapacity"] as? Int) ?? ((d["BatteryData"] as? [String: Any])?["DesignCapacity"] as? Int) ?? 0
    b.maxmAh = (d["AppleRawMaxCapacity"] as? Int) ?? (d["NominalChargeCapacity"] as? Int) ?? 0
    if b.designmAh > 0, b.maxmAh > 0 { b.health = Double(b.maxmAh) / Double(b.designmAh) }
    if let t = d["Temperature"] as? Int { b.tempC = Double(t) / 100 }
    if let v = d["Voltage"] as? Int { b.voltage = Double(v) / 1000 }
    if let v = d["Voltage"] as? Int, let a = d["InstantAmperage"] as? Int {
      let amps = Double(Int16(truncatingIfNeeded: a)) / 1000
      b.watts = abs(Double(v) / 1000 * amps)
    }
    let tr = b.charging ? (d["AvgTimeToFull"] as? Int) : (d["AvgTimeToEmpty"] as? Int)
    if let tr, tr > 0, tr < 65535 { b.minutesLeft = tr }
    b.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    return b
  }

  var glyph: UInt32 {
    let i = min(9, percent / 10)
    if external && (charging || percent < 100) {
      return [0xF089C, 0xF0086, 0xF0087, 0xF0088, 0xF089D, 0xF0089, 0xF089E, 0xF008A, 0xF008B, 0xF0085][i]
    }
    if external { return 0xF0085 }
    return [0xF007A, 0xF007B, 0xF007C, 0xF007D, 0xF007E, 0xF007F, 0xF0080, 0xF0081, 0xF0082, 0xF0079][i]
  }
  var mood: String {
    if fullyCharged || (external && percent >= 100) { return "Fully charged" }
    if charging {
      switch percent {
      case ..<20: return "Gulping power"
      case ..<60: return "Filling the tank"
      case ..<90: return "Topping up"
      default: return "Almost there"
      }
    }
    if external { return "On adapter, not charging" }
    switch percent {
    case ..<10: return "Running on fumes"
    case ..<20: return "Find a charger"
    case ..<50: return "Holding steady"
    case ..<80: return "Cruising"
    default: return "Feeling fresh"
    }
  }
}

/// Health details macOS only exposes through System Information (slow-ish, so load async).
struct BatteryExtra {
  var health: String? = nil, condition: String? = nil, adapter: String? = nil
  static func load() -> BatteryExtra {
    var e = BatteryExtra()
    for line in run("/usr/sbin/system_profiler", ["SPPowerDataType"]).split(separator: "\n") {
      let t = line.trimmingCharacters(in: .whitespaces)
      func val() -> String { String(t.split(separator: ":", maxSplits: 1).last ?? "").trimmingCharacters(in: .whitespaces) }
      if t.hasPrefix("Maximum Capacity:") { e.health = val() }
      else if t.hasPrefix("Condition:") { e.condition = val() }
      else if t.hasPrefix("Wattage (W):") { e.adapter = val() + " W" }
    }
    return e
  }
}

func fmtMinutes(_ m: Int) -> String { m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m" }
