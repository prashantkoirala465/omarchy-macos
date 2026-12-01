import Foundation
import CoreLocation

struct DayForecast: Identifiable { let id = UUID(); let date: Date; let code: Int; let hi: Double; let lo: Double }

final class Weather: NSObject, ObservableObject, CLLocationManagerDelegate {
  static let shared = Weather()
  @Published var temp: Double?
  @Published var feels: Double?
  @Published var wind: Double?
  @Published var humidity: Double?
  @Published var code: Int = 0
  @Published var isDay = true
  @Published var place: String = "Locating…"
  @Published var days: [DayForecast] = []
  @Published var status: String? = nil

  private let lm = CLLocationManager()
  private var coord: CLLocationCoordinate2D?
  private var timer: Timer?
  var onUpdate: (() -> Void)?

  func start() {
    lm.delegate = self
    lm.desiredAccuracy = kCLLocationAccuracyKilometer
    lm.requestWhenInUseAuthorization()
    lm.requestLocation()
    timer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in self?.refresh() }
  }

  func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
    switch m.authorizationStatus {
    case .authorizedAlways, .authorized: m.requestLocation()
    case .denied, .restricted: status = "Location access is off — enable it for barpanel in Privacy settings"; onUpdate?()
    default: break
    }
  }
  func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
    guard let l = locs.last else { return }
    // Round to ~1 km before it leaves the machine.
    coord = CLLocationCoordinate2D(latitude: (l.coordinate.latitude * 100).rounded() / 100,
                                   longitude: (l.coordinate.longitude * 100).rounded() / 100)
    CLGeocoder().reverseGeocodeLocation(l) { [weak self] p, _ in
      DispatchQueue.main.async {
        if Demo.on { return }
        if let p = p?.first { self?.place = [p.locality, p.country].compactMap { $0 }.joined(separator: ", ") }
      }
    }
    refresh()
  }
  func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {
    if coord == nil { status = "Couldn't get your location"; onUpdate?() }
  }

  func refresh() {
    if Demo.on { coord = CLLocationCoordinate2D(latitude: 38.72, longitude: -9.14); place = "Lisbon, Portugal" }
    guard let c = coord else { lm.requestLocation(); return }
    var u = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
    u.queryItems = [
      .init(name: "latitude", value: String(c.latitude)), .init(name: "longitude", value: String(c.longitude)),
      .init(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"),
      .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
      .init(name: "timezone", value: "auto"), .init(name: "forecast_days", value: "7"),
    ]
    URLSession.shared.dataTask(with: u.url!) { [weak self] data, _, err in
      guard let self, let data, err == nil,
            let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let cur = j["current"] as? [String: Any] else {
        DispatchQueue.main.async { self?.status = "Weather unavailable"; self?.onUpdate?() }
        return
      }
      let daily = j["daily"] as? [String: Any] ?? [:]
      let times = daily["time"] as? [String] ?? []
      let codes = daily["weather_code"] as? [Int] ?? []
      let his = daily["temperature_2m_max"] as? [Double] ?? []
      let los = daily["temperature_2m_min"] as? [Double] ?? []
      let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
      var ds: [DayForecast] = []
      for i in 0 ..< min(times.count, codes.count, his.count, los.count) {
        if let d = df.date(from: times[i]) { ds.append(.init(date: d, code: codes[i], hi: his[i], lo: los[i])) }
      }
      DispatchQueue.main.async {
        self.temp = cur["temperature_2m"] as? Double
        self.feels = cur["apparent_temperature"] as? Double
        self.wind = cur["wind_speed_10m"] as? Double
        self.humidity = cur["relative_humidity_2m"] as? Double
        self.code = cur["weather_code"] as? Int ?? 0
        self.isDay = (cur["is_day"] as? Int ?? 1) == 1
        self.days = ds
        self.status = nil
        self.onUpdate?()
      }
    }.resume()
  }

  /// WMO weather code → nerd-font glyph
  static func glyph(_ code: Int, day: Bool = true) -> UInt32 {
    // Omarchy's weather glyphs (shell/plugins/panels/weather/Model.js), keyed by WMO code.
    switch code {
    case 0: return day ? 0xE30D : 0xE32B
    case 1, 2: return day ? 0xE302 : 0xE32E
    case 3: return 0xE33D
    case 45, 48: return day ? 0xE313 : 0xE346
    case 51, 53, 55, 61, 80: return day ? 0xE308 : 0xE333
    case 56, 57, 66, 67: return 0xE3AD
    case 63, 65, 81, 82: return 0xE318
    case 71, 73, 85: return day ? 0xE30A : 0xE327
    case 75, 77, 86: return 0xE31A
    case 95, 96, 99: return 0xE31D
    default: return 0xE33D
    }
  }
  static func describe(_ code: Int) -> String {
    switch code {
    case 0: return "Clear"
    case 1: return "Mostly clear"
    case 2: return "Partly cloudy"
    case 3: return "Overcast"
    case 45, 48: return "Fog"
    case 51...57: return "Drizzle"
    case 61, 63, 80, 81: return "Rain"
    case 65, 82: return "Heavy rain"
    case 66, 67: return "Freezing rain"
    case 71...77, 85, 86: return "Snow"
    case 95: return "Thunderstorm"
    case 96, 99: return "Storm with hail"
    default: return "—"
    }
  }
}
