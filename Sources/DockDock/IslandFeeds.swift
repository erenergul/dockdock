import Charts
import SwiftUI

struct IslandQuote: Equatable {
    let symbol: String
    let currency: String
    let price: Double
    let change: Double
    let points: [Double]
    let date: Date
    static func validated(_ input: String) -> String? {
        let symbol = input.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard (1...18).contains(symbol.utf8.count),
            symbol.range(of: "^[A-Z0-9^][A-Z0-9.=_-]*$", options: .regularExpression) != nil
        else { return nil }
        return symbol
    }
    static func decode(_ data: Data) throws -> Self {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let chart = root["chart"] as? [String: Any],
            let item = (chart["result"] as? [[String: Any]])?.first,
            let meta = item["meta"] as? [String: Any],
            let name = meta["symbol"] as? String, let currency = meta["currency"] as? String,
            let price = meta["regularMarketPrice"] as? Double,
            let clock = meta["regularMarketTime"] as? Double,
            let indicators = item["indicators"] as? [String: Any],
            let bars = (indicators["quote"] as? [[String: Any]])?.first,
            let list = bars["close"] as? [Any]
        else { throw URLError(.cannotParseResponse) }
        let points = list.compactMap { $0 as? Double }
        guard let first = (meta["chartPreviousClose"] as? Double) ?? points.first, first > 0, !points.isEmpty
        else { throw URLError(.badServerResponse) }
        return Self(
            symbol: name, currency: currency, price: price, change: 100 * (price / first - 1), points: points,
            date: Date(timeIntervalSince1970: clock))
    }
}
@MainActor final class IslandFeeds: ObservableObject {
    static let ranges = ["1D": "5m", "1MO": "1d", "3MO": "1d", "1Y": "1wk"]
    private let defaults: UserDefaults?
    @Published private(set) var symbols: [String] = []
    @Published private(set) var quote: IslandQuote?
    @Published private(set) var current = ""
    @Published private(set) var range = "1D"
    @Published private(set) var failed = false
    @Published private(set) var loading = false
    private var next = Date.distantPast
    private var pending: Task<Void, Never>?
    private let client: URLSession
    init(defaults: UserDefaults? = .standard) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 14
        config.httpShouldSetCookies = false
        client = URLSession(configuration: config)
        self.defaults = CommandLine.arguments.contains("--preview") ? nil : defaults
        symbols = Array(
            (self.defaults?.stringArray(forKey: "islandSymbols") ?? []).compactMap(IslandQuote.validated)
                .prefix(12))
        current = symbols.first ?? ""
    }
    func suspend() {
        pending?.cancel()
        pending = nil
        next = .distantPast
        loading = false
        failed = false
    }
    func select(_ input: String, period: String = "1D") {
        guard let symbol = IslandQuote.validated(input), Self.ranges[period] != nil else { return }
        suspend()
        symbols.removeAll { $0 == symbol }
        symbols.insert(symbol, at: 0)
        symbols = Array(symbols.prefix(12))
        current = symbol
        range = period
        defaults?.set(symbols, forKey: "islandSymbols")
        quote = nil
        refresh()
    }
    func remove() {
        suspend()
        symbols.removeAll { $0 == current }
        defaults?.set(symbols, forKey: "islandSymbols")
        current = symbols.first ?? ""
        quote = nil
        refresh()
    }
    func tick(now: Date) {
        if !current.isEmpty && now >= next { refresh() }
    }
    func refresh() {
        guard defaults != nil, !loading, !current.isEmpty, let interval = Self.ranges[range],
            let code = current.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
            let url = URL(
                string:
                    "https://query1.finance.yahoo.com/v8/finance/chart/\(code)?range=\(range.lowercased())&interval=\(interval)"
            )
        else { return }
        loading = true
        pending = Task { [weak self, client] in
            var request = URLRequest(url: url)
            request.setValue("DockDock (macOS)", forHTTPHeaderField: "User-Agent")
            do {
                let (data, response) = try await client.data(for: request)
                guard let self, !Task.isCancelled else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 8_000_000 else {
                    throw URLError(.badServerResponse)
                }
                self.quote = try IslandQuote.decode(data)
                self.failed = false
            } catch {
                guard !Task.isCancelled else { return }
                self?.failed = true
            }
            guard let self, !Task.isCancelled else { return }
            self.loading = false
            self.pending = nil
            self.next = Date().addingTimeInterval(self.failed ? 300 : 180)
        }
    }
    #if DEBUG
        func demo() {
            current = "DEMO"
            symbols = ["DEMO"]
            quote = .init(
                symbol: "DEMO", currency: "USD", price: 108.6, change: 3.15,
                points: [98, 101, 100, 104, 105, 103, 106, 104, 103, 107, 108.6], date: .now)
        }
    #endif
}
struct IslandMarkets: View {
    @ObservedObject var feeds: IslandFeeds
    @State private var symbol = ""
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                TextField(tr("Sembol", "Symbol", "Símbolo"), text: $symbol).frame(width: 108).onSubmit(
                    add)
                Button(tr("İzle", "Track", "Seguir"), action: add).buttonStyle(.bordered).disabled(
                    IslandQuote.validated(symbol) == nil)
                if !feeds.current.isEmpty {
                    Menu(feeds.current) {
                        ForEach(feeds.symbols, id: \.self) { name in Button(name) { feeds.select(name) } }
                        Divider()
                        Button(tr("Listeden çıkar", "Remove", "Quitar")) { feeds.remove() }
                    }.frame(width: 110)
                    ForEach(["1D", "1MO", "3MO", "1Y"], id: \.self) { range in
                        Button(range) { feeds.select(feeds.current, period: range) }.foregroundStyle(
                            feeds.range == range ? .mint : .secondary)
                    }
                }
                Spacer()
                if feeds.loading {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        feeds.refresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }.accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
                }
            }
            if feeds.failed {
                Text(
                    tr(
                        "Veri yenilenemedi. Son değerler eski olabilir.",
                        "Refresh failed. Data may be stale.",
                        "Error al actualizar. Datos posiblemente antiguos.")
                ).font(.callout).foregroundStyle(.orange)
            }
            if let quote = feeds.quote {
                HStack {
                    Text(quote.symbol).font(.headline)
                    Text(quote.price, format: .number.precision(.fractionLength(2...4))).font(
                        .title2.bold())
                    Text(quote.currency).foregroundStyle(.secondary)
                    Text(String(format: "%+.2f%%", quote.change)).foregroundStyle(
                        quote.change < 0 ? Color.orange : .mint)
                    Spacer()
                    Text(quote.date, format: .dateTime.day().month().hour().minute()).font(.caption)
                }
                Chart(Array(quote.points.enumerated()), id: \.offset) { index, value in
                    LineMark(x: .value("i", index), y: .value("p", value)).foregroundStyle(
                        quote.change < 0 ? Color.orange : .mint)
                }.chartXAxis(.hidden).chartYScale(domain: .automatic(includesZero: false))
            } else {
                Spacer()
                Image(systemName: "chart.xyaxis.line").font(.largeTitle).foregroundStyle(
                    IslandPage.markets.tint)
                Text(
                    tr(
                        "Sembol ekle · AAPL, THYAO.IS, BTC-USD", "Add a symbol · AAPL, THYAO.IS, BTC-USD",
                        "Añade un símbolo · AAPL, THYAO.IS, BTC-USD"))
                Spacer()
            }
            Text(
                tr(
                    "Seçilen sembol Yahoo Finance’e gönderilir. Veriler gecikmeli olabilir.",
                    "Selected symbol sent to Yahoo Finance. Quotes may be delayed.",
                    "Símbolo enviado a Yahoo Finance. Los datos pueden tener retraso.")
            ).font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical, 8)
    }
    func add() {
        guard IslandQuote.validated(symbol) != nil else { return }
        feeds.select(symbol)
        symbol = ""
    }
}
