import Charts
import SwiftUI

struct IslandGame: Identifiable, Equatable {
    let id: String
    let home: String
    let away: String
    let score: String
    let status: String
    let live: Bool
    var compact: String { home + " " + score + " " + away }
    static func decode(_ data: Data) throws -> [Self] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let events = root["events"] as? [[String: Any]]
        else { throw URLError(.cannotParseResponse) }
        return events.compactMap { event in
            guard let id = event["id"] as? String, let status = event["status"] as? [String: Any],
                let type = status["type"] as? [String: Any], let state = type["state"] as? String,
                let game = (event["competitions"] as? [[String: Any]])?.first,
                let teams = game["competitors"] as? [[String: Any]],
                let a = teams.first(where: { $0["homeAway"] as? String == "home" }),
                let b = teams.first(where: { $0["homeAway"] as? String == "away" }),
                let home = (a["team"] as? [String: Any])?["abbreviation"] as? String,
                let away = (b["team"] as? [String: Any])?["abbreviation"] as? String
            else { return nil }
            let score =
                state == "pre" ? "–" : (a["score"] as? String ?? "–") + " : " + (b["score"] as? String ?? "–")
            return Self(
                id: id, home: home, away: away, score: score, status: type["shortDetail"] as? String ?? state,
                live: state == "in")
        }.sorted { $0.live && !$1.live }
    }
}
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
    static let leagues = [
        "soccer/tur.1": "Süper Lig", "soccer/eng.1": "Premier League",
        "soccer/uefa.champions": "Champions League", "soccer/esp.1": "La Liga", "basketball/nba": "NBA",
        "football/nfl": "NFL", "baseball/mlb": "MLB",
    ]
    static let ranges = ["1D": "5m", "1MO": "1d", "3MO": "1d", "1Y": "1wk"]
    private let defaults: UserDefaults?
    @Published private(set) var league: String?
    @Published private(set) var symbols: [String] = []
    @Published private(set) var games: [IslandGame] = []
    @Published private(set) var quote: IslandQuote?
    @Published private(set) var current = ""
    @Published private(set) var range = "1D"
    @Published private(set) var errors = Set<IslandPage>()
    @Published private(set) var updated: Date?
    @Published private(set) var loading = Set<IslandPage>()
    @Published var favorite: String?
    private var next: [IslandPage: Date] = [:]
    private var requests: [IslandPage: Task<Void, Never>] = [:]
    private let client: URLSession
    var scoreChange: ((String) -> Void)?
    init(defaults: UserDefaults? = .standard) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 14
        config.httpShouldSetCookies = false
        client = URLSession(configuration: config)
        self.defaults = CommandLine.arguments.contains("--preview") ? nil : defaults
        if let league = self.defaults?.string(forKey: "scoreLeague"), Self.leagues[league] != nil {
            self.league = league
        }
        symbols = Array(
            (self.defaults?.stringArray(forKey: "islandSymbols") ?? []).compactMap(IslandQuote.validated)
                .prefix(12))
        current = symbols.first ?? ""
    }
    private func stop(_ page: IslandPage) {
        requests[page]?.cancel()
        requests[page] = nil
        next[page] = nil
        loading.remove(page)
        errors.remove(page)
    }
    func suspend() {
        stop(.scores)
        stop(.markets)
    }
    func chooseLeague(_ value: String?) {
        stop(.scores)
        league = value.flatMap { Self.leagues[$0] == nil ? nil : $0 }
        defaults?.set(league, forKey: "scoreLeague")
        games = []
        favorite = nil
        updated = nil
        refresh(.scores)
    }
    func select(_ input: String, period: String = "1D") {
        guard let symbol = IslandQuote.validated(input), Self.ranges[period] != nil else { return }
        stop(.markets)
        symbols.removeAll { $0 == symbol }
        symbols.insert(symbol, at: 0)
        symbols = Array(symbols.prefix(12))
        current = symbol
        range = period
        defaults?.set(symbols, forKey: "islandSymbols")
        quote = nil
        refresh(.markets)
    }
    func remove() {
        stop(.markets)
        symbols.removeAll { $0 == current }
        defaults?.set(symbols, forKey: "islandSymbols")
        current = symbols.first ?? ""
        quote = nil
        refresh(.markets)
    }
    func tick(now: Date) {
        for page in [IslandPage.scores, .markets] where now >= next[page] ?? .distantPast { refresh(page) }
    }
    var match: IslandGame? { games.first { $0.id == favorite } ?? games.first(where: \.live) }
    func refresh(_ page: IslandPage) {
        guard defaults != nil, !loading.contains(page) else { return }
        let endpoint: String
        if page == .scores, let league {
            endpoint = "https://site.api.espn.com/apis/site/v2/sports/\(league)/scoreboard"
        } else if page == .markets, !current.isEmpty, let interval = Self.ranges[range],
            let code = current.addingPercentEncoding(withAllowedCharacters: .alphanumerics)
        {
            endpoint =
                "https://query1.finance.yahoo.com/v8/finance/chart/\(code)?range=\(range.lowercased())&interval=\(interval)"
        } else {
            return
        }
        guard let url = URL(string: endpoint) else { return }
        loading.insert(page)
        requests[page] = Task { [weak self, client] in
            var request = URLRequest(url: url)
            request.setValue("DockDock/0.9.5 (macOS)", forHTTPHeaderField: "User-Agent")
            do {
                let (data, response) = try await client.data(for: request)
                guard let self, !Task.isCancelled else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 8_000_000 else {
                    throw URLError(.badServerResponse)
                }
                if page == .scores {
                    let fresh = try IslandGame.decode(data)
                    let tracked = self.match
                    self.games = fresh
                    self.updated = .now
                    if let tracked, tracked.live, let game = fresh.first(where: { $0.id == tracked.id }),
                        game.score != tracked.score
                    {
                        self.scoreChange?(game.compact)
                    }
                } else {
                    self.quote = try IslandQuote.decode(data)
                }
                self.errors.remove(page)
            } catch {
                guard !Task.isCancelled else { return }
                self?.errors.insert(page)
            }
            guard let self, !Task.isCancelled else { return }
            self.loading.remove(page)
            let delay: Double =
                self.errors.contains(page)
                ? 300 : page == .markets ? 180 : self.games.contains(where: \.live) ? 30 : 600
            self.next[page] = Date().addingTimeInterval(delay)
        }
    }
    #if DEBUG
        func demo() {
            league = "soccer/tur.1"
            games = [.init(id: "A", home: "EV", away: "DEP", score: "2 : 1", status: "64′", live: true)]
            current = "DEMO"
            symbols = ["DEMO"]
            quote = .init(
                symbol: "DEMO", currency: "USD", price: 108.6, change: 3.15,
                points: [98, 101, 100, 104, 105, 103, 106, 104, 103, 107, 108.6], date: .now)
        }
    #endif
}
struct IslandLive: View {
    @ObservedObject var feeds: IslandFeeds
    let page: IslandPage
    @State private var symbol = ""
    @State private var league = "soccer/tur.1"
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                if page == .scores {
                    Picker("", selection: $league) {
                        ForEach(IslandFeeds.leagues.keys.sorted(), id: \.self) { key in
                            Text(IslandFeeds.leagues[key] ?? key).tag(key)
                        }
                    }.labelsHidden().frame(width: 170)
                    Button(
                        feeds.league == nil
                            ? tr("ESPN’e bağlan", "Connect ESPN", "Conectar ESPN")
                            : tr("Uygula", "Apply", "Aplicar")
                    ) { feeds.chooseLeague(league) }.buttonStyle(.bordered)
                    if feeds.league != nil {
                        Button(tr("Kapat", "Disconnect", "Desconectar")) { feeds.chooseLeague(nil) }
                    }
                } else {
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
                }
                Spacer()
                if feeds.loading.contains(page) {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        feeds.refresh(page)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }.accessibilityLabel(tr("Yenile", "Refresh", "Actualizar"))
                }
            }
            if feeds.errors.contains(page) {
                Text(
                    tr(
                        "Veri yenilenemedi. Son değerler eski olabilir.",
                        "Refresh failed. Data may be stale.",
                        "Error al actualizar. Datos posiblemente antiguos.")
                ).font(.callout).foregroundStyle(.orange)
            }
            if page == .scores {
                if feeds.games.isEmpty {
                    Spacer()
                    Image(systemName: "sportscourt").font(.largeTitle).foregroundStyle(page.tint)
                    Text(
                        feeds.league == nil
                            ? tr(
                                "Lig seçerek skorları takip et.", "Choose a league to follow scores.",
                                "Elige una liga para seguir resultados.")
                            : tr("Listelenecek maç yok", "No matches", "Sin partidos"))
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(feeds.games) { match in
                                Button {
                                    feeds.favorite = feeds.favorite == match.id ? nil : match.id
                                } label: {
                                    HStack {
                                        Image(systemName: feeds.favorite == match.id ? "pin.fill" : "pin")
                                            .foregroundStyle(.orange)
                                        Text(match.home).frame(width: 75)
                                        Text(match.score).font(.headline.monospacedDigit()).frame(width: 84)
                                        Text(match.away).frame(width: 75)
                                        Spacer()
                                        Text(match.status).lineLimit(1).foregroundStyle(
                                            match.live ? Color.mint : Color.secondary)
                                    }.padding(12).background(
                                        .white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                }
                HStack {
                    Text(
                        tr(
                            "Seçilen lig ESPN’e gönderilir.", "The selected league is sent to ESPN.",
                            "Se envía la liga elegida a ESPN."))
                    Spacer()
                    if let stamp = feeds.updated { Text(stamp, style: .time) }
                }.font(.caption).foregroundStyle(.secondary)
            } else {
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
                    Image(systemName: "chart.xyaxis.line").font(.largeTitle).foregroundStyle(page.tint)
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
            }
        }.padding(.vertical, 8).onAppear { league = feeds.league ?? league }
    }
    func add() {
        guard IslandQuote.validated(symbol) != nil else { return }
        feeds.select(symbol)
        symbol = ""
    }
}
