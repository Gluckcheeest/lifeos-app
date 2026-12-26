import Foundation
import SwiftUI

struct CityResult: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let country: String
    let lat: Double
    let lon: Double
}

struct WeatherNow: Sendable {
    var temp: Double
    var feels: Double
    var code: Int
    var wind: Double
    var high: Double
    var low: Double

    var symbol: String {
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    var title: String {
        switch code {
        case 0: return "Ясно"
        case 1, 2: return "Переменная облачность"
        case 3: return "Пасмурно"
        case 45, 48: return "Туман"
        case 51...57: return "Морось"
        case 61...67, 80...82: return "Дождь"
        case 71...77, 85, 86: return "Снег"
        case 95...99: return "Гроза"
        default: return "Облачно"
        }
    }

    var isWet: Bool { (51...67).contains(code) || (80...82).contains(code) || (95...99).contains(code) }
    var isSnow: Bool { (71...77).contains(code) || code == 85 || code == 86 }

    /// Совет «что надеть» по ощущаемой температуре и осадкам.
    var wear: (symbol: String, text: String) {
        let t = feels
        var base: (String, String)
        switch t {
        case ..<(-5): base = ("snowflake", "Очень холодно: пуховик, шапка, перчатки")
        case ..<5: base = ("thermometer.snowflake", "Холодно: тёплая куртка и шапка")
        case ..<12: base = ("wind", "Прохладно: куртка или плотная кофта")
        case ..<18: base = ("tshirt", "Свежо: лёгкая куртка или худи")
        case ..<24: base = ("tshirt.fill", "Комфортно: футболка и лёгкая кофта")
        default: base = ("sun.max", "Жарко: лёгкая одежда, вода и головной убор")
        }
        if isWet { base.1 += ". Возьми зонт" }
        if isSnow { base.1 += ". Нужна непромокаемая обувь" }
        return base
    }
}

@MainActor
final class WeatherStore: ObservableObject {
    static let shared = WeatherStore()

    @Published var now: WeatherNow?
    @Published var isLoading = false
    @Published var failed = false
    private var loadedAt: Date?
    private var loadedKey = ""

    func refresh(lat: Double, lon: Double, fahrenheit: Bool, force: Bool = false) async {
        let key = "\(lat),\(lon),\(fahrenheit)"
        if !force, let t = loadedAt, key == loadedKey, Date.now.timeIntervalSince(t) < 900, now != nil { return }
        guard lat != 0 || lon != 0 else { return }
        isLoading = true
        failed = false
        defer { isLoading = false }
        var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        comps?.queryItems = [
            URLQueryItem(name: "latitude", value: String(lat)),
            URLQueryItem(name: "longitude", value: String(lon)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code,wind_speed_10m"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "temperature_unit", value: fahrenheit ? "fahrenheit" : "celsius")
        ]
        guard let url = comps?.url else { failed = true; return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let cur = root["current"] as? [String: Any],
                  let daily = root["daily"] as? [String: Any] else { failed = true; return }
            func num(_ v: Any?) -> Double { (v as? NSNumber)?.doubleValue ?? 0 }
            let highs = daily["temperature_2m_max"] as? [Any] ?? []
            let lows = daily["temperature_2m_min"] as? [Any] ?? []
            now = WeatherNow(
                temp: num(cur["temperature_2m"]),
                feels: num(cur["apparent_temperature"]),
                code: Int(num(cur["weather_code"])),
                wind: num(cur["wind_speed_10m"]),
                high: num(highs.first),
                low: num(lows.first)
            )
            loadedAt = .now
            loadedKey = key
        } catch {
            failed = true
        }
    }

    static func search(_ query: String) async -> [CityResult] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        var comps = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        comps?.queryItems = [
            URLQueryItem(name: "name", value: q),
            URLQueryItem(name: "count", value: "8"),
            URLQueryItem(name: "language", value: "ru"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = comps?.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["results"] as? [[String: Any]] else { return [] }
        return items.compactMap { item in
            guard let id = (item["id"] as? NSNumber)?.intValue,
                  let name = item["name"] as? String,
                  let lat = (item["latitude"] as? NSNumber)?.doubleValue,
                  let lon = (item["longitude"] as? NSNumber)?.doubleValue else { return nil }
            return CityResult(id: id, name: name, country: item["country"] as? String ?? "", lat: lat, lon: lon)
        }
    }
}
