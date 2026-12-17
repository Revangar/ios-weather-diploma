import Foundation

struct City: Codable, Sendable, Equatable, Identifiable {
    let id: String
    let name: String
    let country: String
    let region: String
    let latitude: Double
    let longitude: Double
    let timezone: String
    var subtitle: String { [region, country].filter { !$0.isEmpty }.joined(separator: ", ") }
    func matches(_ other: City) -> Bool {
        if id == other.id || (abs(latitude - other.latitude) < 0.01 && abs(longitude - other.longitude) < 0.01) { return true }
        // Reduced-accuracy Core Location can be kilometres away from the geocoded city centre.
        // Keep distinct manually chosen cities distinct; only reconcile a named local geo result.
        guard id.hasPrefix("geo:") || other.id.hasPrefix("geo:") else { return false }
        func normalized(_ value: String) -> String {
            value.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "ru_RU"))
        }
        guard normalized(name) == normalized(other.name), !country.isEmpty, normalized(country) == normalized(other.country),
              !region.isEmpty, normalized(region) == normalized(other.region) else { return false }
        let latitudeDistance = (latitude - other.latitude) * .pi / 180
        let longitudeDistance = (longitude - other.longitude) * .pi / 180
        let haversine = pow(sin(latitudeDistance / 2), 2) + cos(latitude * .pi / 180) * cos(other.latitude * .pi / 180) * pow(sin(longitudeDistance / 2), 2)
        return 6_371_000 * 2 * asin(sqrt(min(1, haversine))) < 10_000
    }
}

struct CurrentWeather: Codable, Sendable, Equatable {
    let time: Date
    let temperature: Double?
    let feelsLike: Double?
    let humidity: Double?
    let precipitation: Double?
    let wind: Double?
    let code: Int?
    let isDay: Bool
}

struct HourWeather: Codable, Sendable, Equatable {
    let time: Date
    let temperature: Double?
    let feelsLike: Double?
    let humidity: Double?
    let precipitation: Double?
    let probability: Double?
    let wind: Double?
    let direction: Double?
    let cloud: Double?
    let code: Int?
    let isDay: Bool
}

struct DayWeather: Codable, Sendable, Equatable {
    let time: Date
    let low: Double?
    let high: Double?
    let code: Int?
    let precipitation: Double?
    let probability: Double?
    let wind: Double?
    let sunrise: Date?
    let sunset: Date?
    let daylight: Double?
    let uv: Double?
}

struct Forecast: Codable, Sendable, Equatable {
    let timezone: String
    let fetchedAt: Date
    let current: CurrentWeather
    let hours: [HourWeather]
    let days: [DayWeather]
    var next24: [HourWeather] {
        let start = floor(current.time.timeIntervalSince1970 / 3600) * 3600
        return Array(hours.filter { $0.time.timeIntervalSince1970 >= start }.prefix(24))
    }
    var isStale: Bool { Date().timeIntervalSince(fetchedAt) > 3600 }
    func hours(on day: DayWeather) -> [HourWeather] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timezone) ?? .gmt
        return hours.filter { calendar.isDate($0.time, inSameDayAs: day.time) }
    }
}

enum WeatherError: LocalizedError, Equatable {
    static func message(for error: Error) -> String {
        if let error = error as? URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
                return L10n.tr("Офлайн: нет связи с погодным сервисом. Повторите обновление позже.")
            case .timedOut: return L10n.tr("Время ожидания ответа истекло. Повторите запрос.")
            default: break
            }
        }
        return error.localizedDescription
    }
    case invalidData, http(Int), emptySearch, invalidQuery, storage(String)
    var errorDescription: String? {
        switch self {
        case .invalidData: L10n.tr("Сервис прислал неполные данные. Попробуйте обновить позже.")
        case .http(let status): L10n.format("Сервис временно недоступен (HTTP %d). Повторите запрос.", status)
        case .emptySearch: L10n.tr("Город не найден. Проверьте название или укажите страну.")
        case .invalidQuery: L10n.tr("Введите не менее двух букв названия города.")
        case .storage(let message): L10n.format("Не удалось сохранить данные: %@", message)
        }
    }
}

enum WeatherCode {
    static func description(_ code: Int?) -> String {
        guard let code else { return L10n.tr("Нет данных о состоянии") }
        return switch code {
        case 0: L10n.tr("Ясно")
        case 1: L10n.tr("Преимущественно ясно")
        case 2: L10n.tr("Переменная облачность")
        case 3: L10n.tr("Пасмурно")
        case 45, 48: L10n.tr("Туман")
        case 51...57: L10n.tr("Морось")
        case 61...67: L10n.tr("Дождь")
        case 71...77, 85, 86: L10n.tr("Снег")
        case 80...82: L10n.tr("Ливни")
        case 95...99: L10n.tr("Гроза")
        default: L10n.tr("Нет данных о состоянии")
        }
    }
    static func symbol(_ code: Int?, isDay: Bool = true) -> String {
        guard let code else { return "questionmark.circle" }
        return switch code {
        case 0, 1: isDay ? "sun.max.fill" : "moon.stars.fill"
        case 2: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51...67, 80...82: "cloud.rain.fill"
        case 71...77, 85, 86: "cloud.snow.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "questionmark.circle"
        }
    }
}

struct WeatherSettings: Sendable, Equatable {
    var fahrenheit = false
    var miles = false
    var twelveHour = false
    static func load(_ defaults: UserDefaults = .standard) -> WeatherSettings {
        .init(fahrenheit: defaults.bool(forKey: "fahrenheit"), miles: defaults.bool(forKey: "miles"),
              twelveHour: defaults.bool(forKey: "twelveHour"))
    }
    func save(_ defaults: UserDefaults = .standard) {
        defaults.set(fahrenheit, forKey: "fahrenheit")
        defaults.set(miles, forKey: "miles")
        defaults.set(twelveHour, forKey: "twelveHour")
    }
    func temperature(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "\(Int((fahrenheit ? value * 1.8 + 32 : value).rounded()))°\(fahrenheit ? "F" : "C")"
    }
    func wind(_ value: Double?) -> String {
        guard let value else { return "—" }
        return L10n.format("%.1f %@", miles ? value * 2.236936 : value, miles ? L10n.tr("миль/ч") : L10n.tr("м/с"))
    }
    func time(_ date: Date, zone: String) -> String {
        WeatherFormat.date(date, zone: zone, format: twelveHour ? "h:mm a" : "HH:mm")
    }
}

enum WeatherFormat {
    static func date(_ date: Date, zone: String, format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "ru")
        formatter.timeZone = TimeZone(identifier: zone) ?? .gmt
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
    static func number(_ value: Double?, suffix: String) -> String {
        guard let value else { return "—" }
        return L10n.format("%.0f%@", value, suffix)
    }
    static func rain(_ value: Double?) -> String {
        guard let value else { return "—" }
        return L10n.format("%.1f мм", value)
    }
    static func duration(_ seconds: Double?) -> String {
        guard let seconds else { return "—" }
        let minutes = Int(seconds / 60)
        return L10n.format("%@ ч %@ мин", String(minutes / 60), String(minutes % 60))
    }
}
