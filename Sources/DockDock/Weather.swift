import SwiftUI

struct WeatherReading: Decodable {
    let temperature_2m: Double
    let weather_code: Int
    let is_day: Int
    let wind_speed_10m: Double
    let relative_humidity_2m: Int

    var icon: String {
        switch weather_code {
        case 0: is_day == 1 ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: is_day == 1 ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 71...77, 85, 86: "cloud.snow.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "cloud.rain.fill"
        }
    }

    static func cityURL(_ name: String) -> URL? {
        let input = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...100).contains(input.count) else { return nil }
        var url = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        url.queryItems = [
            .init(name: "name", value: input), .init(name: "count", value: "1"),
            .init(name: "language", value: tr("tr", "en", "es")),
        ]
        return url.url
    }
}

@MainActor
final class Weather: ObservableObject {
    struct City: Codable {
        let name: String
        let latitude: Double
        let longitude: Double
        let country: String?
    }
    private struct Cities: Decodable { let results: [City]? }
    private struct Report: Decodable { let current: WeatherReading }

    @Published var city: City?
    @Published var reading: WeatherReading?
    @Published var loading = false
    @Published var message = ""
    private var task: Task<Void, Never>?
    private var nextCheck = Date.distantPast

    init() {
        if let data = UserDefaults.standard.data(forKey: "weatherCity") {
            city = try? JSONDecoder().decode(City.self, from: data)
        }
    }

    private func fetch<T: Decodable>(_ url: URL) async throws -> T {
        let (bytes, response) = try await URLSession.shared.data(
            for: URLRequest(url: url, timeoutInterval: 12))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: bytes)
    }

    func refresh(search: String? = nil) {
        guard !loading, search != nil || (city != nil && Date() >= nextCheck) else { return }
        loading = true
        message = ""
        nextCheck = Date().addingTimeInterval(1800)
        task = Task {
            defer { if !Task.isCancelled { loading = false } }
            do {
                var place = city
                if let search {
                    guard let url = WeatherReading.cityURL(search) else { return }
                    let response: Cities = try await fetch(url)
                    place = response.results?.first
                }
                guard let place else {
                    message = tr("Şehir bulunamadı.", "City not found.", "Ciudad no encontrada.")
                    return
                }
                let url = URL(
                    string:
                        "https://api.open-meteo.com/v1/forecast?latitude=\(place.latitude)&longitude=\(place.longitude)&current=temperature_2m,weather_code,is_day,wind_speed_10m,relative_humidity_2m"
                )!
                let report: Report = try await fetch(url)
                guard !Task.isCancelled else { return }
                reading = report.current
                city = place
                UserDefaults.standard.set(try JSONEncoder().encode(place), forKey: "weatherCity")
            } catch {
                if !Task.isCancelled {
                    message = tr("Hava durumu alınamadı.", "Weather unavailable.", "Tiempo no disponible.")
                }
            }
        }
    }

    func forget() {
        task?.cancel()
        city = nil
        reading = nil
        loading = false
        message = ""
        UserDefaults.standard.removeObject(forKey: "weatherCity")
    }
}

struct WeatherPanel: View {
    @ObservedObject var weather: Weather
    @State private var search = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let city = weather.city {
                Text([city.name, city.country].compactMap { $0 }.joined(separator: ", ")).font(.headline)
                if let data = weather.reading {
                    HStack {
                        Image(systemName: data.icon).symbolRenderingMode(.multicolor)
                        Text("\(Int(data.temperature_2m.rounded())) °C")
                    }.font(.largeTitle)
                    LabeledContent(tr("Nem", "Humidity", "Humedad"), value: "\(data.relative_humidity_2m)%")
                    LabeledContent(
                        tr("Rüzgâr", "Wind", "Viento"), value: "\(Int(data.wind_speed_10m.rounded())) km/h")
                }
                Button(tr("Şehri unut", "Forget city", "Olvidar ciudad")) { weather.forget() }
            }
            HStack {
                TextField(tr("Şehir", "City", "Ciudad"), text: $search).textFieldStyle(.roundedBorder)
                    .onSubmit {
                        if WeatherReading.cityURL(search) != nil { weather.refresh(search: search) }
                    }
                Button(tr("Bağlan", "Connect", "Conectar")) { weather.refresh(search: search) }
                    .disabled(WeatherReading.cityURL(search) == nil || weather.loading)
            }
            if weather.loading { ProgressView().controlSize(.small) }
            if !weather.message.isEmpty { Text(weather.message) }
            Text(
                tr(
                    "Şehir adı ve şehrin koordinatları Open-Meteo’ya gönderilir. Bu kart etkinse 30 dakikada bir yenilenir.",
                    "Sends city name and city coordinates to Open-Meteo. Refreshes every 30 minutes while enabled.",
                    "Envía a Open-Meteo el nombre y las coordenadas de la ciudad. Se actualiza cada 30 minutos mientras está activo."
                )
            ).font(.caption)
            Link(
                "Open-Meteo · GeoNames · CC BY 4.0", destination: URL(string: "https://open-meteo.com/")!
            )
        }.onAppear { weather.refresh() }
    }
}
