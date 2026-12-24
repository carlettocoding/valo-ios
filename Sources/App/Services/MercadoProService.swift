import Foundation
import Observation
import SwiftUI

// MARK: - Accesibilidad Visual: Selector de Tamaño de Texto (Estilo Valo)

enum MercadoTextSizeMode: String, CaseIterable, Codable, Identifiable {
    case compact = "size-sm"
    case normal = "size-md"
    case large = "size-lg"
    case extraLarge = "size-xl"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compact: return "Compacto"
        case .normal: return "Normal"
        case .large: return "Amplio"
        case .extraLarge: return "Extra Grande"
        }
    }

    var icon: String {
        switch self {
        case .compact: return "minus.magnifyingglass"
        case .normal: return "iphone"
        case .large: return "plus.magnifyingglass"
        case .extraLarge: return "eyeglasses"
        }
    }

    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .compact: return .small
        case .normal: return .large
        case .large: return .xxLarge
        case .extraLarge: return .accessibility1
        }
    }
}

// MARK: - Modelos de Datos de Valo Mercado Pro (Cloudflare Workers + D1)

enum MercadoStoreGroup: String, Codable {
    case live
    case superMarket
    case pharma
    case custom
    case local
}

struct MercadoStoreOption: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var name: String
    var group: MercadoStoreGroup

    var displayLabel: String {
        switch group {
        case .live: return "\(name) (En vivo)"
        case .custom: return "⭐ \(name)"
        default: return name
        }
    }
}

enum VenezuelaMercadoCatalog {
    static let liveStores: [MercadoStoreOption] = [
        MercadoStoreOption(id: "farmatodo", name: "Farmatodo", group: .live),
        MercadoStoreOption(id: "plazas", name: "Automercados Plaza's", group: .live),
        MercadoStoreOption(id: "farmadon", name: "Farmadon", group: .live),
        MercadoStoreOption(id: "despensallena", name: "Despensa Llena", group: .live),
        MercadoStoreOption(id: "mafabre", name: "Mafabre Víveres", group: .live),
        MercadoStoreOption(id: "locatel", name: "Locatel", group: .live),
        MercadoStoreOption(id: "saas", name: "Farmacia SAAS", group: .live)
    ]

    static let superStores: [MercadoStoreOption] = [
        MercadoStoreOption(id: "gama", name: "Gama (Excelsior Gama)", group: .superMarket),
        MercadoStoreOption(id: "central", name: "Central Madeirense", group: .superMarket),
        MercadoStoreOption(id: "forum", name: "Forum SuperMayorista", group: .superMarket),
        MercadoStoreOption(id: "unicasa", name: "Supermercados Unicasa", group: .superMarket),
        MercadoStoreOption(id: "plansuarez", name: "Plan Suárez", group: .superMarket),
        MercadoStoreOption(id: "luz", name: "Automercados Luz", group: .superMarket),
        MercadoStoreOption(id: "luvebras", name: "Luvebras", group: .superMarket),
        MercadoStoreOption(id: "rio", name: "Río Supermarket", group: .superMarket),
        MercadoStoreOption(id: "makro", name: "Makro / Redvital", group: .superMarket),
        MercadoStoreOption(id: "luxor", name: "Supermercados Luxor", group: .superMarket),
        MercadoStoreOption(id: "hiperlider", name: "Hiperlíder", group: .superMarket),
        MercadoStoreOption(id: "biomercados", name: "BioMercados", group: .superMarket),
        MercadoStoreOption(id: "elparral", name: "El Parral", group: .superMarket),
        MercadoStoreOption(id: "sandiego", name: "Automercados San Diego", group: .superMarket),
        MercadoStoreOption(id: "kalea", name: "Kalea", group: .superMarket),
        MercadoStoreOption(id: "paramo", name: "Supermercado Páramo", group: .superMarket)
    ]

    static let pharmaStores: [MercadoStoreOption] = [
        MercadoStoreOption(id: "farmahorro", name: "Farmahorro", group: .pharma),
        MercadoStoreOption(id: "farmarket", name: "Farmarket", group: .pharma),
        MercadoStoreOption(id: "farmabien", name: "FarmaBien", group: .pharma),
        MercadoStoreOption(id: "farmaplus", name: "Farmaplus", group: .pharma)
    ]

    static let localStores: [MercadoStoreOption] = [
        MercadoStoreOption(id: "chino", name: "Supermercado Asiático (\"Chino\")", group: .local)
    ]

    static func allBuiltIn() -> [MercadoStoreOption] {
        liveStores + superStores + pharmaStores + localStores
    }
}

struct MercadoProductDTO: Codable, Equatable {
    var ean: String?
    var name: String?
    var brand: String?
    var image_url: String?
}

struct MercadoStorePriceDTO: Codable, Equatable, Identifiable {
    var ean: String?
    var store_id: String
    var store_name: String
    var price: Double
    var currency: String // "USD" o "VES"
    var source: String?  // "live_api" o "user_report"
    var updated_at: String?

    var id: String { "\(store_id)-\(currency)-\(price)" }
}

struct MercadoScanResponseDTO: Codable, Equatable {
    var ok: Bool?
    var ean: String?
    var product: MercadoProductDTO?
    var prices: [MercadoStorePriceDTO]?
}

struct MercadoTextHitDTO: Codable, Equatable, Identifiable {
    var ean: String?
    var name: String
    var brand: String?
    var store_id: String?
    var store_name: String
    var price: Double
    var currency: String
    var image_url: String?

    var id: String { "\(store_id ?? store_name)-\(ean ?? "")-\(name)-\(price)" }
}

struct MercadoTextSearchResponseDTO: Codable, Equatable {
    var query: String?
    var savedProducts: [MercadoProductDTO]?
    var liveResults: [MercadoTextHitDTO]?
}

enum MercadoItemCurrency: String, CaseIterable, Codable, Identifiable {
    case usd = "USD"
    case eur = "EUR"
    case ves = "VES"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .usd: return "REF / USD ($)"
        case .eur: return "REF / EUR (€)"
        case .ves: return "Bolívares (Bs)"
        }
    }

    static func fromCode(_ raw: String) -> MercadoItemCurrency {
        switch raw.uppercased() {
        case "VES": return .ves
        case "EUR": return .eur
        default: return .usd
        }
    }
}

struct MercadoCartItem: Identifiable, Codable, Equatable {
    var id: String
    var ean: String
    var name: String
    var storeName: String
    var price: Double
    var currency: MercadoItemCurrency
    var qty: Int
    var done: Bool
}

struct MercadoPersistedState: Codable, Equatable {
    var rateOption: RateOption = .dolar
    var customRateText: String? = nil
    var activeStoreId: String = "farmatodo"
    var budgetText: String = ""
    var items: [MercadoCartItem] = []
    var customStores: [MercadoStoreOption] = []
    var textSize: MercadoTextSizeMode = .normal
}

enum MercadoAPIError: Error {
    case unauthorizedPin
    case badServerResponse
}

struct MercadoAuthCheckDTO: Codable {
    var ok: Bool?
    var protected: Bool?
    var authorized: Bool?
}

// MARK: - Cliente HTTP y Estado Reactivo de Valo Mercado Pro

enum MercadoAPIClient {
    static let baseURLString = "https://valo-mercado.carlettocoding.workers.dev"

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 18
        cfg.timeoutIntervalForResource = 30
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    private static func makeAuthorizedRequest(url: URL, pin: String, method: String = "GET") -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        let cleanPin = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanPin.isEmpty {
            req.setValue(cleanPin, forHTTPHeaderField: "X-Valo-Pin")
        }
        return req
    }

    static func verifyPin(_ pin: String) async throws -> MercadoAuthCheckDTO {
        guard let url = URL(string: "\(baseURLString)/api/auth-check") else {
            throw URLError(.badURL)
        }
        let req = makeAuthorizedRequest(url: url, pin: pin)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw MercadoAPIError.badServerResponse
        }
        if http.statusCode == 401 {
            throw MercadoAPIError.unauthorizedPin
        }
        guard (200..<300).contains(http.statusCode) else {
            throw MercadoAPIError.badServerResponse
        }
        return try JSONDecoder().decode(MercadoAuthCheckDTO.self, from: data)
    }

    static func scanBarcode(ean: String, hint: String = "", pin: String) async throws -> MercadoScanResponseDTO {
        let cleanEan = ean.filter(\.isNumber)
        var components = URLComponents(string: "\(baseURLString)/api/scan/\(cleanEan)")
        let trimmedHint = hint.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedHint.isEmpty {
            components?.queryItems = [URLQueryItem(name: "hint", value: trimmedHint)]
        }
        guard let url = components?.url else {
            throw URLError(.badURL)
        }
        let req = makeAuthorizedRequest(url: url, pin: pin)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw MercadoAPIError.badServerResponse
        }
        if http.statusCode == 401 {
            throw MercadoAPIError.unauthorizedPin
        }
        guard (200..<300).contains(http.statusCode) else {
            throw MercadoAPIError.badServerResponse
        }
        return try JSONDecoder().decode(MercadoScanResponseDTO.self, from: data)
    }

    static func searchByText(query: String, pin: String) async throws -> MercadoTextSearchResponseDTO {
        var components = URLComponents(string: "\(baseURLString)/api/search")
        components?.queryItems = [URLQueryItem(name: "q", value: query)]
        guard let url = components?.url else {
            throw URLError(.badURL)
        }
        let req = makeAuthorizedRequest(url: url, pin: pin)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw MercadoAPIError.badServerResponse
        }
        if http.statusCode == 401 {
            throw MercadoAPIError.unauthorizedPin
        }
        guard (200..<300).contains(http.statusCode) else {
            throw MercadoAPIError.badServerResponse
        }
        return try JSONDecoder().decode(MercadoTextSearchResponseDTO.self, from: data)
    }

    struct SavePricePayload: Encodable {
        let ean: String
        let name: String
        let store_id: String
        let store_name: String
        let price: Double
        let currency: String
    }

    static func saveShelfPrice(
        ean: String,
        name: String,
        storeId: String,
        storeName: String,
        price: Double,
        currency: MercadoItemCurrency,
        pin: String
    ) async throws -> MercadoScanResponseDTO {
        guard let url = URL(string: "\(baseURLString)/api/price") else {
            throw URLError(.badURL)
        }
        var req = makeAuthorizedRequest(url: url, pin: pin, method: "POST")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload = SavePricePayload(
            ean: ean,
            name: name,
            store_id: storeId,
            store_name: storeName,
            price: price,
            currency: currency.rawValue
        )
        req.httpBody = try JSONEncoder().encode(payload)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw MercadoAPIError.badServerResponse
        }
        if http.statusCode == 401 {
            throw MercadoAPIError.unauthorizedPin
        }
        guard (200..<300).contains(http.statusCode) else {
            throw MercadoAPIError.badServerResponse
        }
        return try JSONDecoder().decode(MercadoScanResponseDTO.self, from: data)
    }
}

@Observable
@MainActor
final class MercadoProViewModel {
    private static let storageKey = "valo_ios_mercado_pro_state_v1"
    private static let pinStorageKey = "valo_ios_mercado_dev_pin_v1"

    var state: MercadoPersistedState
    var showTextSizePanel: Bool = false
    var showCustomStoreField: Bool = false
    var customStoreInput: String = ""

    // Pared de Bloqueo por PIN de Desarrollo (nunca hardcodeado en el código)
    var savedPin: String
    var pinInputText: String = ""
    var isPinUnlocked: Bool = false
    var isVerifyingPin: Bool = false
    var hasCheckedBootAuth: Bool = false
    var pinErrorMessage: String? = nil

    // Búsqueda y Escaneo
    var showLiveScanner: Bool = false
    var lookupText: String = ""
    var isLoadingLookup: Bool = false

    // Producto Escaneado y Comparativa
    var currentScannedEan: String = ""
    var scannedResponse: MercadoScanResponseDTO? = nil
    var isUnlistedManualMode: Bool = false
    var eanHintInput: String = ""
    var isLinkingHint: Bool = false

    // Formulario de Precio en Anaquel
    var manualProdName: String = ""
    var manualProdPriceText: String = ""
    var manualProdCurrency: MercadoItemCurrency = .usd
    var manualProdQty: Int = 1
    var isSavingShelfPrice: Bool = false

    // Resultados de Búsqueda por Texto
    var textSearchResults: [MercadoTextHitDTO] = []
    var showTextResultsCard: Bool = false

    init() {
        var loadedState: MercadoPersistedState
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(MercadoPersistedState.self, from: data) {
            loadedState = decoded
        } else {
            loadedState = MercadoPersistedState()
        }
        if let globalSizeRaw = UserDefaults.standard.string(forKey: "valo_ios_global_text_size"),
           let globalMode = MercadoTextSizeMode(rawValue: globalSizeRaw) {
            loadedState.textSize = globalMode
        }
        let storedPin = UserDefaults.standard.string(forKey: Self.pinStorageKey) ?? ""
        self.state = loadedState
        self.savedPin = storedPin
        self.isPinUnlocked = !storedPin.isEmpty
    }

    func checkInitialAuthIfNeeded() async {
        guard !hasCheckedBootAuth else { return }
        hasCheckedBootAuth = true
        do {
            let check = try await MercadoAPIClient.verifyPin(savedPin)
            if check.authorized == true {
                isPinUnlocked = true
                pinErrorMessage = nil
            } else {
                lockSession(errorMessage: nil)
            }
        } catch MercadoAPIError.unauthorizedPin {
            lockSession(errorMessage: savedPin.isEmpty ? nil : "El PIN guardado expiró o cambió. Ingresa el nuevo PIN.")
        } catch {
            // Si no hay red momentáneamente y ya tenía PIN guardado, mantener vista abierta para ver carrito local
            if savedPin.isEmpty {
                isPinUnlocked = false
            }
        }
    }

    func submitAccessPin(store: ValoStore) async {
        let candidate = pinInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else {
            pinErrorMessage = "Ingresa tu PIN de desarrollo."
            return
        }
        isVerifyingPin = true
        pinErrorMessage = nil
        defer { isVerifyingPin = false }

        do {
            let res = try await MercadoAPIClient.verifyPin(candidate)
            if res.authorized == true {
                savedPin = candidate
                UserDefaults.standard.set(candidate, forKey: Self.pinStorageKey)
                pinInputText = ""
                withAnimation(.snappy) {
                    isPinUnlocked = true
                }
                store.triggerSuccessHaptic()
                store.showToast("Mercado Pro desbloqueado")
            } else {
                pinErrorMessage = "PIN incorrecto. Verifica e intenta de nuevo."
            }
        } catch MercadoAPIError.unauthorizedPin {
            pinErrorMessage = "PIN incorrecto. Verifica e intenta de nuevo."
        } catch {
            pinErrorMessage = "No se pudo conectar con el servidor para validar el PIN."
        }
    }

    func lockSession(errorMessage: String? = nil) {
        savedPin = ""
        pinInputText = ""
        showLiveScanner = false
        UserDefaults.standard.removeObject(forKey: Self.pinStorageKey)
        pinErrorMessage = errorMessage
        withAnimation(.snappy) {
            isPinUnlocked = false
        }
    }

    func persist() {
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    var allAvailableStores: [MercadoStoreOption] {
        state.customStores + VenezuelaMercadoCatalog.allBuiltIn()
    }

    var activeStore: MercadoStoreOption {
        if let found = allAvailableStores.first(where: { $0.id == state.activeStoreId }) {
            return found
        }
        return VenezuelaMercadoCatalog.liveStores[0]
    }

    func selectStore(_ storeId: String) {
        state.activeStoreId = storeId
        showCustomStoreField = false
        persist()
    }

    func registerCustomStore(rawName: String) -> MercadoStoreOption? {
        let trimmed = String(rawName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !trimmed.isEmpty else { return nil }

        let folded = trimmed
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let slugChars = folded.map { c -> Character in
            (c.isLetter || c.isNumber) ? c : "-"
        }
        let collapsed = String(slugChars)
            .components(separatedBy: "-")
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let slug = "custom-\(String(collapsed.prefix(30)))"
        guard slug != "custom-" else { return nil }

        let option = MercadoStoreOption(id: slug, name: trimmed, group: .custom)
        if !state.customStores.contains(where: { $0.id == slug }) {
            state.customStores.insert(option, at: 0)
        }
        state.activeStoreId = slug
        customStoreInput = ""
        showCustomStoreField = false
        persist()
        return option
    }

    func setTextSize(_ mode: MercadoTextSizeMode) {
        state.textSize = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "valo_ios_global_text_size")
        persist()
    }

    func openUnlistedProductRegistration(prefillName: String) {
        currentScannedEan = ""
        isUnlistedManualMode = true
        showTextResultsCard = false
        let cleaned = prefillName.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDigitsOnly = !cleaned.isEmpty && cleaned.allSatisfy(\.isNumber) && cleaned.count >= 8
        manualProdName = isDigitsOnly ? "" : cleaned
        manualProdPriceText = ""
        manualProdCurrency = .usd
        manualProdQty = 1
        scannedResponse = MercadoScanResponseDTO(
            ok: true,
            ean: "",
            product: MercadoProductDTO(ean: "", name: nil, brand: nil, image_url: nil),
            prices: []
        )
    }

    func activeRate(from store: ValoStore) -> Double {
        switch state.rateOption {
        case .euro:
            return store.activeEurRate > 0 ? store.activeEurRate : max(store.activeUsdRate, 1)
        case .promedio:
            return store.promedioRate > 0 ? store.promedioRate : max(store.activeUsdRate, 1)
        case .usdt:
            return store.snapshot.usdtP2p > 0 ? store.snapshot.usdtP2p : max(store.activeUsdRate, 1)
        case .propia:
            let typed = MathEvaluator.evaluate(state.customRateText ?? "")
            if typed > 0 { return typed }
            let globalCustom = MathEvaluator.evaluate(store.customRateText)
            if globalCustom > 0 { return globalCustom }
            return store.activeUsdRate > 0 ? store.activeUsdRate : 1
        default:
            return store.activeUsdRate > 0 ? store.activeUsdRate : 1
        }
    }

    var activeSymbol: String {
        state.rateOption == .euro ? "€" : "$"
    }

    func priceToBs(_ price: Double, currencyCode: String, bcvUsd: Double, bcvEur: Double = 0) -> Double {
        let code = currencyCode.uppercased()
        if code == "VES" { return price }
        if code == "EUR" {
            let safeEur = bcvEur > 0 ? bcvEur : (bcvUsd > 0 ? bcvUsd : 1)
            return price * safeEur
        }
        let safeBcv = bcvUsd > 0 ? bcvUsd : 1
        return price * safeBcv
    }

    func sortedPrices(bcvUsd: Double, bcvEur: Double = 0) -> [(dto: MercadoStorePriceDTO, bsEquiv: Double, usdBcvEquiv: Double)] {
        let list = scannedResponse?.prices ?? []
        let safeBcv = bcvUsd > 0 ? bcvUsd : 1
        return list.map { p in
            let bs = priceToBs(p.price, currencyCode: p.currency, bcvUsd: safeBcv, bcvEur: bcvEur)
            let usd = bs / safeBcv
            return (p, bs, usd)
        }
        .sorted { $0.bsEquiv < $1.bsEquiv }
    }

    func performScanOrLookup(rawQuery: String, store: ValoStore) async {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let digitsOnly = trimmed.filter(\.isNumber)
        let withoutSpaces = trimmed.replacingOccurrences(of: " ", with: "")
        let isBarcode = digitsOnly.count >= 8 && digitsOnly.count == withoutSpaces.count

        isLoadingLookup = true
        defer { isLoadingLookup = false }

        do {
            if isBarcode {
                showTextResultsCard = false
                let resp = try await MercadoAPIClient.scanBarcode(ean: digitsOnly, pin: savedPin)
                applyScannedProduct(ean: digitsOnly, response: resp, bcvUsd: store.activeUsdRate, bcvEur: store.activeEurRate)
            } else {
                let resp = try await MercadoAPIClient.searchByText(query: trimmed, pin: savedPin)
                textSearchResults = resp.liveResults ?? []
                showTextResultsCard = true
            }
        } catch MercadoAPIError.unauthorizedPin {
            lockSession(errorMessage: "Sesión restringida. Ingresa tu PIN de desarrollo.")
            store.showToast("Ingresa el PIN de desarrollo")
        } catch {
            store.showToast("Error de red al consultar catálogos")
        }
    }

    func applyScannedProduct(ean: String, response: MercadoScanResponseDTO, bcvUsd: Double, bcvEur: Double = 0) {
        currentScannedEan = ean
        scannedResponse = response
        let prodName = response.product?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pricesCount = response.prices?.count ?? 0
        isUnlistedManualMode = prodName.isEmpty || pricesCount == 0
        manualProdName = prodName
        if prodName.isEmpty {
            eanHintInput = ""
        }

        let ranked = sortedPrices(bcvUsd: bcvUsd, bcvEur: bcvEur)
        if let activeMatch = ranked.first(where: { $0.dto.store_id == state.activeStoreId }) ?? ranked.first {
            manualProdPriceText = ValoFormat.bankAmount(activeMatch.dto.price)
            manualProdCurrency = MercadoItemCurrency.fromCode(activeMatch.dto.currency)
        } else {
            manualProdPriceText = ""
            manualProdCurrency = .usd
        }
    }

    func linkNewBarcodeWithHint(store: ValoStore) async {
        let hint = eanHintInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hint.count >= 2, !currentScannedEan.isEmpty else {
            store.showToast("Escribe al menos 2 letras del producto")
            return
        }
        isLinkingHint = true
        defer { isLinkingHint = false }

        do {
            let resp = try await MercadoAPIClient.scanBarcode(ean: currentScannedEan, hint: hint, pin: savedPin)
            applyScannedProduct(ean: currentScannedEan, response: resp, bcvUsd: store.activeUsdRate, bcvEur: store.activeEurRate)
            let count = resp.prices?.count ?? 0
            if count > 0 {
                store.triggerSuccessHaptic()
                store.showToast("Código vinculado con \(count) precios en vivo")
            } else {
                store.showToast("Nombre asignado. Ingresa el precio del anaquel.")
            }
        } catch MercadoAPIError.unauthorizedPin {
            lockSession(errorMessage: "Sesión restringida. Ingresa tu PIN de desarrollo.")
        } catch {
            store.showToast("Error al vincular en catálogos")
        }
    }

    func saveShelfPriceAndAddToCart(store: ValoStore) async {
        let cleanName = manualProdName.trimmingCharacters(in: .whitespacesAndNewlines)
        let price = MathEvaluator.evaluate(manualProdPriceText)
        guard !cleanName.isEmpty, price > 0 else {
            store.showToast("Ingresa nombre y precio válido")
            return
        }

        let chosenStore: MercadoStoreOption
        if showCustomStoreField, let savedCustom = registerCustomStore(rawName: customStoreInput) {
            chosenStore = savedCustom
        } else {
            chosenStore = activeStore
        }

        addItemToCart(
            ean: currentScannedEan,
            name: cleanName,
            storeName: chosenStore.name,
            price: price,
            currency: manualProdCurrency,
            qty: manualProdQty,
            store: store
        )

        isSavingShelfPrice = true
        defer { isSavingShelfPrice = false }

        do {
            let updated = try await MercadoAPIClient.saveShelfPrice(
                ean: currentScannedEan,
                name: cleanName,
                storeId: chosenStore.id,
                storeName: chosenStore.name,
                price: price,
                currency: manualProdCurrency,
                pin: savedPin
            )
            if !currentScannedEan.isEmpty {
                applyScannedProduct(ean: currentScannedEan, response: updated, bcvUsd: store.activeUsdRate, bcvEur: store.activeEurRate)
            } else if let assignedEan = updated.ean, !assignedEan.isEmpty {
                applyScannedProduct(ean: assignedEan, response: updated, bcvUsd: store.activeUsdRate, bcvEur: store.activeEurRate)
            }
        } catch MercadoAPIError.unauthorizedPin {
            lockSession(errorMessage: "PIN requerido para sincronizar precios en la nube.")
        } catch {
            // El artículo ya quedó guardado localmente en el carrito aunque falle la red
        }
    }

    func addItemToCart(
        ean: String,
        name: String,
        storeName: String,
        price: Double,
        currency: MercadoItemCurrency,
        qty: Int,
        store: ValoStore
    ) {
        let item = MercadoCartItem(
            id: UUID().uuidString,
            ean: ean,
            name: name,
            storeName: storeName,
            price: price,
            currency: currency,
            qty: max(1, qty),
            done: false
        )
        withAnimation(.snappy) {
            state.items.insert(item, at: 0)
            persist()
        }
        store.triggerSuccessHaptic()
        store.showToast("Agregado: \(name)")
    }

    func itemSubtotalBs(_ item: MercadoCartItem, store: ValoStore) -> Double {
        let q = Double(max(1, item.qty))
        let rate = activeRate(from: store)
        switch item.currency {
        case .ves:
            return item.price * q
        case .eur:
            let eurRate = (state.rateOption == .euro) ? rate : (store.activeEurRate > 0 ? store.activeEurRate : rate)
            return item.price * q * eurRate
        case .usd:
            if state.rateOption == .euro {
                let usdRate = store.activeUsdRate > 0 ? store.activeUsdRate : rate
                return item.price * q * usdRate
            }
            return item.price * q * rate
        }
    }

    func cartTotals(store: ValoStore) -> (fx: Double, bs: Double) {
        let rate = activeRate(from: store)
        var totalBs = 0.0
        for it in state.items {
            totalBs += itemSubtotalBs(it, store: store)
        }
        let totalFx = rate > 0 ? (totalBs / rate) : 0
        return (totalFx, totalBs)
    }

    func toggleCartItem(id: String) {
        guard let idx = state.items.firstIndex(where: { $0.id == id }) else { return }
        state.items[idx].done.toggle()
        persist()
    }

    func adjustCartItemQty(id: String, delta: Int, store: ValoStore) {
        guard let idx = state.items.firstIndex(where: { $0.id == id }) else { return }
        let next = state.items[idx].qty + delta
        guard (1...999).contains(next) else { return }
        state.items[idx].qty = next
        persist()
        store.triggerHaptic(.light)
    }

    func removeCartItem(id: String) {
        withAnimation(.snappy) {
            state.items.removeAll { $0.id == id }
            persist()
        }
    }

    func clearCart() {
        withAnimation(.snappy) {
            state.items = []
            persist()
        }
    }
}
