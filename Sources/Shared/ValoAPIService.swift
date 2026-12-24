import Foundation

// MARK: - Almacenamiento Compartido Resiliente (App + WidgetKit)

enum SharedStorage {
    static let appGroupId = "group.com.carlitos.valoMobile"

    private static let snapshotKey = "valo_rate_snapshot_v1"
    private static let pmAccountsKey = "valo_pm_accounts_v1"
    private static let pmActiveIdKey = "valo_pm_active_id_v1"
    private static let calcHistoryKey = "valo_calc_history_v1"
    private static let shoppingKey = "valo_shopping_state_v1"
    private static let customRateKey = "valo_custom_rate_v1"
    private static let lastNotifiedBcvDateKey = "valo_last_notified_bcv_date"
    private static let notificationsEnabledKey = "valo_bcv_notifications_enabled"
    private static let lastBgCheckTextKey = "valo_last_bg_check_text_v1"
    private static let bgScheduleStatusKey = "valo_bg_schedule_status_v1"

    private static var groupDefaults: UserDefaults? {
        UserDefaults(suiteName: appGroupId)
    }

    private static func saveData(_ data: Data, forKey key: String) {
        UserDefaults.standard.set(data, forKey: key)
        groupDefaults?.set(data, forKey: key)
    }

    private static func loadData(forKey key: String) -> Data? {
        if let d = UserDefaults.standard.data(forKey: key) {
            return d
        }
        return groupDefaults?.data(forKey: key)
    }

    static func saveSnapshot(_ snapshot: RateSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            saveData(data, forKey: snapshotKey)
        }
    }

    static func loadSnapshot() -> RateSnapshot {
        guard let data = loadData(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(RateSnapshot.self, from: data) else {
            return .empty
        }
        return decoded
    }

    static func savePagoMovilAccounts(_ accounts: [PagoMovilAccount]) {
        if let data = try? JSONEncoder().encode(accounts) {
            saveData(data, forKey: pmAccountsKey)
        }
    }

    static func loadPagoMovilAccounts() -> [PagoMovilAccount] {
        guard let data = loadData(forKey: pmAccountsKey),
              let decoded = try? JSONDecoder().decode([PagoMovilAccount].self, from: data) else {
            return []
        }
        return decoded
    }

    static var activePagoMovilId: String? {
        get { UserDefaults.standard.string(forKey: pmActiveIdKey) ?? groupDefaults?.string(forKey: pmActiveIdKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: pmActiveIdKey)
            groupDefaults?.set(newValue, forKey: pmActiveIdKey)
        }
    }

    static func saveCalcHistory(_ list: [CalcHistoryItem]) {
        let trimmed = Array(list.prefix(45))
        if let data = try? JSONEncoder().encode(trimmed) {
            saveData(data, forKey: calcHistoryKey)
        }
    }

    static func loadCalcHistory() -> [CalcHistoryItem] {
        guard let data = loadData(forKey: calcHistoryKey),
              let decoded = try? JSONDecoder().decode([CalcHistoryItem].self, from: data) else {
            return []
        }
        return decoded
    }

    static func saveShoppingState(_ state: ShoppingState) {
        if let data = try? JSONEncoder().encode(state) {
            saveData(data, forKey: shoppingKey)
        }
    }

    static func loadShoppingState() -> ShoppingState {
        guard let data = loadData(forKey: shoppingKey),
              let decoded = try? JSONDecoder().decode(ShoppingState.self, from: data) else {
            return ShoppingState()
        }
        return decoded
    }

    static var customRate: Double {
        get { UserDefaults.standard.double(forKey: customRateKey) }
        set { UserDefaults.standard.set(newValue, forKey: customRateKey) }
    }

    static var lastNotifiedBcvDate: String {
        get { UserDefaults.standard.string(forKey: lastNotifiedBcvDateKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: lastNotifiedBcvDateKey) }
    }

    static var notificationsEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: notificationsEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: notificationsEnabledKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: notificationsEnabledKey) }
    }

    static var lastBackgroundCheckText: String {
        get { UserDefaults.standard.string(forKey: lastBgCheckTextKey) ?? "En espera del primer ciclo" }
        set { UserDefaults.standard.set(newValue, forKey: lastBgCheckTextKey) }
    }

    static var backgroundScheduleStatusText: String {
        get { UserDefaults.standard.string(forKey: bgScheduleStatusKey) ?? "Programando..." }
        set { UserDefaults.standard.set(newValue, forKey: bgScheduleStatusKey) }
    }
}

// MARK: - Cliente HTTP Oficial (DolarVzla + DolarAPI + CriptoYa Binance P2P — Cero Yadio)

enum ValoAPIService {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        return URLSession(configuration: config)
    }()

    static let caracasTimeZone = TimeZone(identifier: "America/Caracas") ?? TimeZone(secondsFromGMT: -14400)!

    static func venezuelaTimestampString(_ date: Date = Date()) -> String {
        let tf = DateFormatter()
        tf.locale = Locale(identifier: "es_VE")
        tf.timeZone = caracasTimeZone
        tf.dateFormat = "dd/MM hh:mm a"
        return tf.string(from: date)
    }

    static func applyDolarVzlaJSON(_ data: Data, existing: RateSnapshot = SharedStorage.loadSnapshot()) -> RateSnapshot? {
        guard let decoded = try? JSONDecoder().decode(DolarVzlaResponse.self, from: data),
              decoded.current.usd > 0 else {
            return nil
        }
        var next = existing
        let todayVe = venezuelaDateString()
        if isDateAfter(decoded.current.date, todayVe) {
            next.bcvUsd = decoded.previous.usd > 0 ? decoded.previous.usd : decoded.current.usd
            next.bcvEur = decoded.previous.eur > 0 ? decoded.previous.eur : decoded.current.eur
            next.hayTasaNueva = true
            next.tasaNuevaUsd = decoded.current.usd
            next.tasaNuevaEur = decoded.current.eur
            next.tasaNuevaRawDate = decoded.current.date
            next.tasaNuevaFechaTexto = formatVigenciaLabel(decoded.current.date)
        } else {
            next.bcvUsd = decoded.current.usd
            next.bcvEur = decoded.current.eur
            next.hayTasaNueva = false
            next.tasaNuevaUsd = 0
            next.tasaNuevaEur = 0
            next.tasaNuevaRawDate = ""
            next.tasaNuevaFechaTexto = ""
        }
        next.lastUpdateText = venezuelaTimestampString()
        SharedStorage.saveSnapshot(next)
        return next
    }

    static func venezuelaDateString(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = caracasTimeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func isDateAfter(_ dateStr1: String, _ dateStr2: String) -> Bool {
        let n1 = Int(dateStr1.filter(\.isNumber).prefix(8)) ?? 0
        let n2 = Int(dateStr2.filter(\.isNumber).prefix(8)) ?? 0
        return n1 > 0 && n2 > 0 && n1 > n2
    }

    static func parseLocalNoonDate(_ raw: String) -> Date? {
        let clean = String(raw.prefix(10))
        let parts = clean.split(whereSeparator: { $0 == "-" || $0 == "/" })
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else { return nil }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = 12
        return Calendar(identifier: .gregorian).date(from: comps)
    }

    private static let weekdaysEs = ["", "Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"]

    private static let officialSudebanNonBankingDates: Set<String> = [
        // 2026 (Cronograma Oficial SUDEBAN)
        "2026-01-01", "2026-01-12", "2026-01-19", "2026-02-16", "2026-02-17",
        "2026-03-19", "2026-04-02", "2026-04-03", "2026-05-01", "2026-05-18",
        "2026-06-08", "2026-06-24", "2026-06-29", "2026-07-24", "2026-09-14",
        "2026-10-12", "2026-10-26", "2026-11-23", "2026-12-14", "2026-12-24",
        "2026-12-25", "2026-12-31",
        // 2027 (Cronograma Oficial SUDEBAN)
        "2027-01-01", "2027-01-11", "2027-01-18", "2027-02-08", "2027-02-09",
        "2027-03-19", "2027-03-25", "2027-03-26", "2027-04-19", "2027-05-01",
        "2027-05-10", "2027-05-31", "2027-06-24", "2027-06-28", "2027-07-05",
        "2027-07-24", "2027-10-12", "2027-10-25", "2027-11-01", "2027-11-22",
        "2027-12-13", "2027-12-24", "2027-12-25", "2027-12-31"
    ]

    private static let fixedNationalMonthDays: Set<String> = [
        "01-01", "03-19", "04-19", "05-01", "06-24", "07-05", "07-24", "10-12", "12-24", "12-25", "12-31"
    ]

    /// Verifica en memoria si una fecha en horario de Caracas es día hábil bancario BCV / SUDEBAN
    static func isVenezuelaBankingDay(_ date: Date = Date()) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = caracasTimeZone
        let weekday = cal.component(.weekday, from: date) // 1 = Dom, 7 = Sáb
        if weekday == 1 || weekday == 7 {
            return false
        }
        let iso = venezuelaDateString(date)
        if officialSudebanNonBankingDates.contains(iso) {
            return false
        }
        let md = String(iso.suffix(5))
        if fixedNationalMonthDays.contains(md) {
            return false
        }
        return true
    }

    static func formatVigenciaLabel(_ dateStr: String) -> String {
        guard let dateObj = parseLocalNoonDate(dateStr) else { return "Próximo Día" }
        let cal = Calendar(identifier: .gregorian)
        let weekday = cal.component(.weekday, from: dateObj) // 1 = Dom ... 7 = Sáb
        let day = cal.component(.day, from: dateObj)
        let month = cal.component(.month, from: dateObj)
        let dm = String(format: "%02d/%02d", day, month)
        let dayName = (1...7).contains(weekday) ? weekdaysEs[weekday] : "Fecha"
        return "\(dayName) \(dm)"
    }

    // DTOs privados
    private struct DolarVzlaResponse: Decodable {
        struct RateBlock: Decodable {
            let date: String
            let usd: Double
            let eur: Double
        }
        let current: RateBlock
        let previous: RateBlock
    }

    private struct DolarApiItem: Decodable {
        let promedio: Double?
        let fecha: String?
        let fechaActualizacion: String?
    }

    private struct CriptoYaResponse: Decodable {
        let ask: Double?
        let bid: Double?
    }

    static func fetchLiveRates(existing: RateSnapshot = SharedStorage.loadSnapshot()) async -> RateSnapshot {
        var next = existing
        var gotBcv = false
        var successCount = 0
        let todayVe = venezuelaDateString()

        // 1. Primario: DolarVzla BCV Current + Previous
        if let url = URL(string: "https://rates.dolarvzla.com/bcv/current.json?t=\(Int(Date().timeIntervalSince1970))") {
            if let (data, resp) = try? await session.data(from: url),
               let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let parsed = applyDolarVzlaJSON(data, existing: next) {
                next = parsed
                gotBcv = true
                successCount += 2
            }
        }

        // 2. Fallback BCV: DolarAPI Históricos
        if !gotBcv {
            async let usdReq = session.data(from: URL(string: "https://ve.dolarapi.com/v1/historicos/dolares/oficial")!)
            async let eurReq = session.data(from: URL(string: "https://ve.dolarapi.com/v1/historicos/euros/oficial")!)
            if let (uData, _) = try? await usdReq,
               let (eData, _) = try? await eurReq,
               let uList = try? JSONDecoder().decode([DolarApiItem].self, from: uData),
               let eList = try? JSONDecoder().decode([DolarApiItem].self, from: eData),
               uList.count >= 2, eList.count >= 2 {
                let uCurr = uList[uList.count - 1]
                let uPrev = uList[uList.count - 2]
                let eCurr = eList[eList.count - 1]
                let ePrev = eList[eList.count - 2]
                let currDate = String((uCurr.fecha ?? "").prefix(10))

                if isDateAfter(currDate, todayVe) {
                    next.bcvUsd = uPrev.promedio ?? next.bcvUsd
                    next.bcvEur = ePrev.promedio ?? next.bcvEur
                    next.hayTasaNueva = true
                    next.tasaNuevaUsd = uCurr.promedio ?? 0
                    next.tasaNuevaEur = eCurr.promedio ?? 0
                    next.tasaNuevaRawDate = currDate
                    next.tasaNuevaFechaTexto = formatVigenciaLabel(currDate)
                } else {
                    next.bcvUsd = uCurr.promedio ?? next.bcvUsd
                    next.bcvEur = eCurr.promedio ?? next.bcvEur
                    next.hayTasaNueva = false
                }
                gotBcv = true
                successCount += 2
            }
        }

        // 3. Fallback simple DolarAPI Oficial
        if !gotBcv {
            if let url = URL(string: "https://ve.dolarapi.com/v1/dolares/oficial"),
               let (data, _) = try? await session.data(from: url),
               let item = try? JSONDecoder().decode(DolarApiItem.self, from: data),
               let prom = item.promedio, prom > 0 {
                next.bcvUsd = prom
                successCount += 1
            }
            if let url = URL(string: "https://ve.dolarapi.com/v1/euros/oficial"),
               let (data, _) = try? await session.data(from: url),
               let item = try? JSONDecoder().decode(DolarApiItem.self, from: data),
               let prom = item.promedio, prom > 0 {
                next.bcvEur = prom
                successCount += 1
            }
        }

        // 4. Estricto CriptoYa Binance P2P (Prohibido Yadio)
        if let url = URL(string: "https://criptoya.com/api/binancep2p/USDT/VES/1"),
           let (data, resp) = try? await session.data(from: url),
           let http = resp as? HTTPURLResponse, http.statusCode == 200,
           let p2p = try? JSONDecoder().decode(CriptoYaResponse.self, from: data),
           let ask = p2p.ask, let bid = p2p.bid, ask > 0, bid > 0 {
            next.usdtP2p = (ask + bid) / 2.0
            successCount += 1
        }

        if successCount > 0 {
            next.lastUpdateText = venezuelaTimestampString()
            SharedStorage.saveSnapshot(next)
        }

        return next
    }

    static func fetchHistory(source: HistorySource) async throws -> [HistoricalPoint] {
        guard let url = URL(string: "https://ve.dolarapi.com/v1/historicos/\(source.endpointPath)") else {
            return []
        }
        let (data, _) = try await session.data(from: url)
        let rawList = try JSONDecoder().decode([DolarApiItem].self, from: data)
        let points: [HistoricalPoint] = rawList.compactMap { item in
            guard let f = item.fecha,
                  let val = item.promedio, val > 0,
                  let dateObj = parseLocalNoonDate(f) else { return nil }
            return HistoricalPoint(date: dateObj, dateStr: String(f.prefix(10)), value: val)
        }.sorted { $0.date < $1.date }
        return points
    }
}
