import AppKit
import SwiftUI

// Agents — macOS take on Omarchy's omarchy.agents bar widget. Omarchy's widget is a usage
// monitor; here it shows Claude Code's local usage (from ~/.local/bin/agent-usage, which reads
// the transcripts in ~/.claude/projects) plus how many sessions are running right now.

final class AgentsModel: ObservableObject {
  static let shared = AgentsModel()
  let file = NSHomeDirectory() + "/.local/state/omarchy/agents/usage/claude.json"
  @Published var rec: [String: Any] = [:]
  private var timer: Timer?
  private var busy = false

  func start() {
    load(); refresh()
    timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in self?.refresh() }
  }
  func load() {
    guard let d = FileManager.default.contents(atPath: file),
          let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }
    rec = j
    push()
  }
  func refresh() {
    guard !busy else { return }
    busy = true
    DispatchQueue.global().async { [weak self] in
      _ = run("/usr/bin/python3", ["-I", NSHomeDirectory() + "/.local/bin/agent-usage"])
      DispatchQueue.main.async { self?.busy = false; self?.load() }
    }
  }
  var running: Int { rec["running"] as? Int ?? 0 }
  func int(_ k: String) -> Int { (rec[k] as? NSNumber)?.intValue ?? 0 }

  /// Bar icon: bright while a Claude session is running, dim when none are.
  func push() {
    bar(["--set", "agents", "icon.color=\(Palette.shared.argb("foreground", 0xCBE0F0, alpha: running > 0 ? "ff" : "8c"))"])
  }
}

func fmtTokens(_ n: Int) -> String {
  switch n {
  case 1_000_000...: return String(format: "%.1fM", Double(n) / 1e6)
  case 1_000...: return String(format: "%.1fk", Double(n) / 1e3)
  default: return "\(n)"
  }
}

func prettyModel(_ id: String) -> String {
  // claude-opus-5-5 → Opus 5.5
  let p = id.replacingOccurrences(of: "claude-", with: "").split(separator: "-")
  guard let name = p.first else { return id }
  let ver = p.dropFirst().prefix(2).joined(separator: ".")
  return name.prefix(1).uppercased() + name.dropFirst() + (ver.isEmpty ? "" : " " + ver)
}

struct AgentsPanel: View {
  @ObservedObject var m: AgentsModel

  var days: [[String: Any]] { m.rec["recentDays"] as? [[String: Any]] ?? [] }
  var models: [(String, Int)] {
    ((m.rec["modelUsage"] as? [String: Any]) ?? [:]).map { ($0.key, ($0.value as? NSNumber)?.intValue ?? 0) }.sorted { $0.1 > $1.1 }
  }

  var phrases: [String] {
    var out = ["\(fmtTokens(m.int("weekTokens"))) tokens this week", "\(fmtTokens(m.int("todayTotalTokens"))) tokens today",
               "\(m.int("todayPrompts")) prompts · \(m.int("todaySessions")) sessions today"]
    if let top = models.first { out.append("Top model \(prettyModel(top.0))") }
    if let busiest = days.max(by: { ($0["messageCount"] as? Int ?? 0) < ($1["messageCount"] as? Int ?? 0) }),
       let d = busiest["date"] as? String, let date = ISO8601DateFormatter.day.date(from: d) {
      out.append("Busiest day " + DateFormatter.weekday.string(from: date))
    }
    return out
  }

  var body: some View {
    PanelCard(width: 380) {
      VStack(alignment: .leading, spacing: px(16)) {
        OHero(icon: 0x20, title: "Agents", rotating: phrases) {
          HStack(spacing: px(6)) {
            OIconButton(icon: 0xF0450, help: "Refresh") { m.refresh() }
            OIconButton(icon: 0xF0415, help: "New Claude Code session") {
              PanelController.shared.close(); openTerminal("claude")
            }
          }
        }
        .overlay(alignment: .leading) { RobotMark(size: 24) }
        provider
      }
    }
    .onAppear { m.refresh() }
  }

  var provider: some View {
    VStack(alignment: .leading, spacing: px(12)) {
      HStack(spacing: 0) {
        RobotMark(size: 16)
        Text("Claude Code").font(T.font(12, .bold)).foregroundStyle(T.fg).padding(.leading, px(10))
        Text(m.running > 0 ? "\(m.running) running" : "idle").font(T.font(10)).foregroundStyle(m.running > 0 ? T.accent : T.darker(1.55))
          .padding(.leading, px(8))
        Spacer(minLength: 0)
        OIconButton(icon: 0xF018D, help: "Open Claude Code") { PanelController.shared.close(); openTerminal("claude") }
      }
      VStack(spacing: px(6)) {
        OStat(label: "Today", value: "\(fmtTokens(m.int("todayTotalTokens"))) tokens")
        OStat(label: "Prompts", value: "\(m.int("todayPrompts")) today · \(m.int("weekPrompts")) this week")
        OStat(label: "Sessions", value: "\(m.int("todaySessions")) today · \(m.int("weekSessions")) this week")
      }
      week
      if !models.isEmpty {
        VStack(alignment: .leading, spacing: px(8)) {
          OSection("MODELS · 7 DAYS")
          let total = max(1, models.reduce(0) { $0 + $1.1 })
          ForEach(models.prefix(4), id: \.0) { mdl, n in
            HStack(spacing: px(10)) {
              Text(prettyModel(mdl)).font(T.font(11)).foregroundStyle(T.fg).lineLimit(1)
                .frame(width: px(110), alignment: .leading)
              Meter(f: Double(n) / Double(total))
              Text(fmtTokens(n)).font(T.font(11)).foregroundStyle(T.darker(1.55)).frame(width: px(52), alignment: .trailing)
            }
          }
        }
      }
    }
    .opacity(m.running > 0 || m.int("todayPrompts") > 0 ? 1 : 0.45)
  }

  var week: some View {
    let maxv = max(1, days.map { $0["messageCount"] as? Int ?? 0 }.max() ?? 1)
    return VStack(alignment: .leading, spacing: px(8)) {
      OSection("LAST 7 DAYS", value: "\(fmtTokens(m.int("weekTokens"))) tokens")
      HStack(alignment: .bottom, spacing: px(6)) {
        ForEach(Array(days.enumerated()), id: \.offset) { i, d in
          let v = d["messageCount"] as? Int ?? 0
          VStack(spacing: px(4)) {
            Rectangle().fill(i == days.count - 1 ? T.accent : T.fg.opacity(0.55))
              .frame(height: max(px(2), px(46) * CGFloat(v) / CGFloat(maxv)))
            Text(weekday(d["date"] as? String)).font(T.font(9)).foregroundStyle(T.darker(1.55))
          }
          .frame(maxWidth: .infinity)
          .help("\(fmtTokens(v)) tokens · \(d["prompts"] as? Int ?? 0) prompts")
        }
      }
      .frame(height: px(64), alignment: .bottom)
    }
  }

  func weekday(_ s: String?) -> String {
    guard let s, let d = ISO8601DateFormatter.day.date(from: s) else { return "" }
    return String(DateFormatter.weekday.string(from: d).prefix(2))
  }
}

/// Omarchy agents meter: 4px pill track (fg α0.18), fg fill (shares here, so never urgent).
struct Meter: View {
  let f: Double
  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(T.fg.opacity(0.18))
        Capsule().fill(T.fg).frame(width: g.size.width * min(1, max(0, f)))
      }
    }
    .frame(height: px(4))
  }
}

extension ISO8601DateFormatter {
  static let day: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter(); f.formatOptions = [.withFullDate]; f.timeZone = .current; return f
  }()
}
extension DateFormatter {
  static let weekday: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEEE"; return f }()
}

/// The bar's robot glyph (nf-md-robot_outline) drawn as a vector, so its full width shows.
struct RobotMark: View {
  let size: CGFloat
  var body: some View {
    GlyphShape(cp: 0xF16A3).fill(T.fg).frame(width: px(size), height: px(size))
  }
}
