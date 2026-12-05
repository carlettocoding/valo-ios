import Foundation
import Observation
import SwiftUI
import WidgetKit
import UIKit

enum MainTab: Hashable {
    case calculator
    case tools
    case history
}

enum EditDirection {
    case divisa
    case bs
}

@Observable
@MainActor
final class ValoStore {
    // Navegación global
    var selectedTab: MainTab = .calculator
    var showQuickPagoMovilSheet: Bool = false
    var showSettingsSheet: Bool = false

    // Tema visual del sistema (nil = Automático iOS, .light, .dark)
    var appearanceOverrideRaw: String = UserDefaults.standard.string(forKey: "valo_appearance_override") ?? "system" {
        didSet { UserDefaults.standard.set(appearanceOverrideRaw, forKey: "valo_appearance_override") }
    }

    var preferredColorScheme: ColorScheme? {
        switch appearanceOverrideRaw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    // Cotizaciones y Estado
    var snapshot: RateSnapshot = SharedStorage.loadSnapshot()
    var isSyncing: Bool = false
    var dayMode: RateDayMode = .hoy
    var activeOption: RateOption = .dolar
    var customRateText: String = SharedStorage.customRate > 0 ? ValoFormat.bankAmount(SharedStorage.customRate) : ""

    // Tasa Histórica en Calculadora
    var usingHistoricalRate: Bool = false
    var historicalDate: Date = Date()
    var historicalRateValue: Double = 0
    var historicalStatusText: String = ""

    // Campos de Conversión
    var divisaInput: String = ""
    var bsInput: String = ""
    var lastEdited: EditDirection = .divisa

    // Historiales y Herramientas Persistentes
    var calcHistory: [CalcHistoryItem] = SharedStorage.loadCalcHistory()
    var historyCache: [HistorySource: [HistoricalPoint]] = [:]
    var pmAccounts: [PagoMovilAccount] = SharedStorage.loadPagoMovilAccounts()
    var activePmId: String? = SharedStorage.activePagoMovilId
    var shopping: ShoppingState = SharedStorage.loadShoppingState()

    // Notificaciones BCV
    var lastNetworkSyncDate: Date? = nil
    var notificationsEnabled: Bool = SharedStorage.notificationsEnabled {
        didSet {
            SharedStorage.notificationsEnabled = notificationsEnabled
            if notificationsEnabled {
                Task {
                    _ = await BcvNotificationManager.requestPermissionIfNeeded()
                    BcvNotificationManager.scheduleNextRefresh()
                }
            }
        }
    }

    // Toast ligero nativo
    var toastMessage: String? = nil

    // MARK: - Tasas Computadas

    var activeUsdRate: Double {
        snapshot.activeUsd(mode: dayMode)
    }

    var activeEurRate: Double {
        snapshot.activeEur(mode: dayMode)
    }

    var promedioRate: Double {
        snapshot.promedio(mode: dayMode)
    }

    var effectiveConverterRate: Double {
        if usingHistoricalRate && historicalRateValue > 0 {
            return historicalRateValue
        }
        switch activeOption {
        case .dolar: return activeUsdRate
        case .euro: return activeEurRate
        case .usdt: return snapshot.usdtP2p
        case .promedio: return promedioRate
        case .propia: return MathEvaluator.evaluate(customRateText)
        }
    }

    var currentResultDisplay: String {
        let rate = effectiveConverterRate
        guard rate > 0 else { return "Bs 0,00" }
        if lastEdited == .divisa {
            let div = MathEvaluator.evaluate(divisaInput)
            guard !divisaInput.trimmingCharacters(in: .whitespaces).isEmpty else { return "Bs 0,00" }
            return ValoFormat.bs(div * rate, maxDecimals: 2)
        } else {
            let bs = MathEvaluator.evaluate(bsInput)
            guard !bsInput.trimmingCharacters(in: .whitespaces).isEmpty else { return "Bs 0,00" }
            let div = bs / rate
            return "\(ValoFormat.simple(div)) \(activeOption.currencyCode)"
        }
    }

    var currentCalculatedBsAmount: Double {
        let rate = effectiveConverterRate
        if lastEdited == .bs {
            return MathEvaluator.evaluate(bsInput)
        } else {
            let div = MathEvaluator.evaluate(divisaInput)
            return rate > 0 ? (div * rate) : 0
        }
    }

    // MARK: - Sincronización de Red (No bloqueante para animaciones de UI)

    func refreshRates(force: Bool = true) async {
        guard !isSyncing else { return }
        if !force, let last = lastNetworkSyncDate, Date().timeIntervalSince(last) < 60 {
            return
        }
        isSyncing = true
        let previousSnapshot = snapshot
        let updated = await ValoAPIService.fetchLiveRates(existing: snapshot)
        isSyncing = false
        lastNetworkSyncDate = Date()

        let ratesChanged = (updated.bcvUsd != previousSnapshot.bcvUsd) ||
                           (updated.bcvEur != previousSnapshot.bcvEur) ||
                           (updated.usdtP2p != previousSnapshot.usdtP2p) ||
                           (updated.hayTasaNueva != previousSnapshot.hayTasaNueva)

        snapshot = updated
        if !updated.hayTasaNueva {
            dayMode = .hoy
        }
        if ratesChanged {
            recalculateConverter()
            Task.detached(priority: .utility) {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        await BcvNotificationManager.checkAndNotifyIfNewRate(updated)
    }

    func loadHistorySeries(_ source: HistorySource) async -> [HistoricalPoint] {
        if let cached = historyCache[source], !cached.isEmpty {
            return cached
        }
        if let fetched = try? await ValoAPIService.fetchHistory(source: source), !fetched.isEmpty {
            historyCache[source] = fetched
            return fetched
        }
        return []
    }

    func applyHistoricalDate(_ date: Date) async {
        let source: HistorySource
        switch activeOption {
        case .euro: source = .euroBcv
        case .usdt: source = .paralelo
        default: source = .dolarBcv
        }

        let series = await loadHistorySeries(source)
        let targetStr = ValoAPIService.venezuelaDateString(date)
        let candidates = series.filter { $0.dateStr <= targetStr }
        let match = candidates.last
        if let match {
            historicalRateValue = match.value
            usingHistoricalRate = true
            let dLabel = ValoFormat.shortDateFormatter.string(from: match.date)
            let suffix = match.dateStr == targetStr ? "" : " (día hábil previo)"
            historicalStatusText = "Tasa del \(dLabel)\(suffix): \(ValoFormat.bs(match.value))"
            recalculateConverter()
        } else {
            historicalStatusText = "Sin cotización disponible para esa fecha."
        }
    }

    func clearHistoricalRate() {
        usingHistoricalRate = false
        historicalRateValue = 0
        historicalStatusText = ""
        recalculateConverter()
    }

    // MARK: - Lógica Bidireccional del Conversor

    func onDivisaEdited(_ newValue: String) {
        divisaInput = newValue
        lastEdited = .divisa
        let rate = effectiveConverterRate
        guard rate > 0 else { return }
        if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
            bsInput = ""
            return
        }
        let div = MathEvaluator.evaluate(newValue)
        bsInput = ValoFormat.bankAmount(div * rate)
    }

    func onBsEdited(_ newValue: String) {
        bsInput = newValue
        lastEdited = .bs
        let rate = effectiveConverterRate
        guard rate > 0 else { return }
        if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
            divisaInput = ""
            return
        }
        let bs = MathEvaluator.evaluate(newValue)
        divisaInput = String(format: "%.2f", bs / rate).replacingOccurrences(of: ".", with: ",")
    }

    func onCustomRateEdited(_ newValue: String) {
        customRateText = newValue
        let val = MathEvaluator.evaluate(newValue)
        if val > 0 {
            SharedStorage.customRate = val
        }
        recalculateConverter()
    }

    func recalculateConverter() {
        if lastEdited == .divisa {
            onDivisaEdited(divisaInput)
        } else {
            onBsEdited(bsInput)
        }
    }

    func clearConverter() {
        divisaInput = ""
        bsInput = ""
        triggerHaptic(.light)
    }

    // MARK: - Copiado Inteligente y Registro en Historial

    func copyConverterNumber() {
        let rate = effectiveConverterRate
        guard rate > 0 else { return }

        let numberToCopy: Double
        if lastEdited == .bs {
            let bs = MathEvaluator.evaluate(bsInput)
            numberToCopy = bs > 0 ? (bs / rate) : MathEvaluator.evaluate(divisaInput)
        } else {
            let div = MathEvaluator.evaluate(divisaInput)
            numberToCopy = div > 0 ? (div * rate) : MathEvaluator.evaluate(bsInput)
        }

        guard numberToCopy > 0 else { return }
        let formatted = ValoFormat.bankAmount(numberToCopy)
        UIPasteboard.general.string = formatted
        recordCurrentCalculation()
        triggerSuccessHaptic()
        showToast("Copiado: \(formatted)")
    }

    func copyConverterDetail() {
        let rate = effectiveConverterRate
        let div = MathEvaluator.evaluate(divisaInput)
        let bs = MathEvaluator.evaluate(bsInput)
        guard rate > 0 && (div > 0 || bs > 0) else { return }

        let origen = (lastEdited == .bs) ? ValoFormat.bs(bs, maxDecimals: 2) : "\(activeOption.symbol)\(ValoFormat.simple(div))"
        let detail = """
        Conversión: \(origen)
        Tasa aplicada: \(ValoFormat.bs(rate)) (\(activeOption.fullTitle))
        Total: \(currentResultDisplay)
        """
        UIPasteboard.general.string = detail
        recordCurrentCalculation()
        triggerSuccessHaptic()
        showToast("Detalle copiado al portapapeles")
    }

    func recordCurrentCalculation() {
        let rate = effectiveConverterRate
        let div = MathEvaluator.evaluate(divisaInput)
        let bs = MathEvaluator.evaluate(bsInput)
        guard rate > 0 && (div > 0 || bs > 0) else { return }

        let totalBs = bs > 0 ? bs : (div * rate)
        let totalDiv = div > 0 ? div : (bs / rate)

        if let first = calcHistory.first,
           abs(first.bsTotal - totalBs) < 0.01 && first.option == activeOption {
            return
        }

        let item = CalcHistoryItem(
            id: UUID().uuidString,
            dateText: ValoFormat.historyTimestampFormatter.string(from: Date()),
            option: activeOption,
            rateValue: rate,
            divisaInput: divisaInput.isEmpty ? ValoFormat.bankAmount(totalDiv) : divisaInput,
            bsInput: bsInput.isEmpty ? ValoFormat.bankAmount(totalBs) : bsInput,
            divisaTotal: totalDiv,
            bsTotal: totalBs,
            timestamp: Date()
        )
        calcHistory.insert(item, at: 0)
        SharedStorage.saveCalcHistory(calcHistory)
    }

    func reloadHistoryItem(_ item: CalcHistoryItem) {
        activeOption = item.option
        usingHistoricalRate = true
        historicalRateValue = item.rateValue
        historicalStatusText = "Registro guardado (\(item.dateText)): \(ValoFormat.bs(item.rateValue))"
        divisaInput = item.divisaInput
        bsInput = item.bsInput
        lastEdited = .divisa
        selectedTab = .calculator
        triggerHaptic(.medium)
    }

    func deleteHistoryItems(at offsets: IndexSet) {
        calcHistory.remove(atOffsets: offsets)
        SharedStorage.saveCalcHistory(calcHistory)
    }

    func clearAllCalcHistory() {
        calcHistory.removeAll()
        SharedStorage.saveCalcHistory([])
    }

    // MARK: - Pago Móvil

    var activePmAccount: PagoMovilAccount? {
        if let id = activePmId, let found = pmAccounts.first(where: { $0.id == id }) {
            return found
        }
        return pmAccounts.first
    }

    func savePmAccount(_ account: PagoMovilAccount) {
        if let idx = pmAccounts.firstIndex(where: { $0.id == account.id }) {
            pmAccounts[idx] = account
        } else {
            pmAccounts.append(account)
        }
        activePmId = account.id
        SharedStorage.activePagoMovilId = account.id
        SharedStorage.savePagoMovilAccounts(pmAccounts)
        Task.detached(priority: .utility) { WidgetCenter.shared.reloadAllTimelines() }
        triggerSuccessHaptic()
    }

    func selectPmAccount(_ id: String) {
        activePmId = id
        SharedStorage.activePagoMovilId = id
        Task.detached(priority: .utility) { WidgetCenter.shared.reloadAllTimelines() }
        triggerHaptic(.light)
    }

    func deletePmAccounts(at offsets: IndexSet) {
        pmAccounts.remove(atOffsets: offsets)
        if let first = pmAccounts.first, activePmAccount == nil {
            activePmId = first.id
            SharedStorage.activePagoMovilId = first.id
        }
        SharedStorage.savePagoMovilAccounts(pmAccounts)
        Task.detached(priority: .utility) { WidgetCenter.shared.reloadAllTimelines() }
    }

    // MARK: - Lista de Compras

    func persistShopping() {
        SharedStorage.saveShoppingState(shopping)
    }

    // MARK: - Deep Links y Feedback Háptico

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "valo" else { return }
        switch url.host {
        case "pagomovil":
            selectedTab = .calculator
            showQuickPagoMovilSheet = true
        case "tools":
            selectedTab = .tools
        case "history":
            selectedTab = .history
        default:
            selectedTab = .calculator
        }
    }

    func showToast(_ text: String) {
        withAnimation(.snappy) {
            toastMessage = text
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if toastMessage == text {
                withAnimation(.snappy) {
                    toastMessage = nil
                }
            }
        }
    }

    func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    func triggerSuccessHaptic() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
