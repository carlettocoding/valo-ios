import SwiftUI
import Charts

enum HistorySubTab: String, CaseIterable, Identifiable {
    case rates = "Tasas Históricas"
    case calcs = "Mis Cálculos"
    var id: String { rawValue }
}

enum HistoryQuickRange: Int, CaseIterable, Identifiable {
    case d10 = 10
    case m1 = 30
    case m3 = 90
    case m6 = 180
    case y1 = 365

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .d10: return "10D"
        case .m1: return "1M"
        case .m3: return "3M"
        case .m6: return "6M"
        case .y1: return "1A"
        }
    }
}

struct HistoryTabView: View {
    @Bindable var store: ValoStore
    @State private var subTab: HistorySubTab = .rates
    @State private var source: HistorySource = .dolarBcv
    @State private var quickRange: HistoryQuickRange = .m1
    @State private var useMonthFilter: Bool = false
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    @State private var fullSeries: [HistoricalPoint] = []
    @State private var isLoading: Bool = false
    @State private var selectedChartDate: Date? = nil

    private let monthNames = [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]

    private var availableYears: [Int] {
        let years = Set(fullSeries.map { Calendar.current.component(.year, from: $0.date) })
        return years.isEmpty ? [Calendar.current.component(.year, from: Date())] : years.sorted(by: >)
    }

    private var filteredPoints: [HistoricalPoint] {
        guard !fullSeries.isEmpty else { return [] }
        let cal = Calendar.current
        if useMonthFilter {
            return fullSeries.filter {
                cal.component(.year, from: $0.date) == selectedYear &&
                cal.component(.month, from: $0.date) == selectedMonth
            }
        } else {
            let maxDate = fullSeries.last!.date
            let cutoff: Date
            switch quickRange {
            case .d10: cutoff = cal.date(byAdding: .day, value: -10, to: maxDate) ?? maxDate
            case .m1: cutoff = cal.date(byAdding: .month, value: -1, to: maxDate) ?? maxDate
            case .m3: cutoff = cal.date(byAdding: .month, value: -3, to: maxDate) ?? maxDate
            case .m6: cutoff = cal.date(byAdding: .month, value: -6, to: maxDate) ?? maxDate
            case .y1: cutoff = cal.date(byAdding: .year, value: -1, to: maxDate) ?? maxDate
            }
            let slice = fullSeries.filter { $0.date >= cutoff }
            return slice.count >= 2 ? slice : Array(fullSeries.suffix(2))
        }
    }

    private var selectedPoint: HistoricalPoint? {
        guard let target = selectedChartDate, !filteredPoints.isEmpty else { return nil }
        return filteredPoints.min(by: { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Sección", selection: $subTab) {
                        ForEach(HistorySubTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if subTab == .rates {
                    ratesHistorySections
                } else {
                    savedCalculationsSection
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Historial")
            .toolbar {
                if subTab == .calcs && !store.calcHistory.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Vaciar", role: .destructive) {
                            store.clearAllCalcHistory()
                        }
                    }
                }
            }
            .task(id: source) {
                isLoading = true
                fullSeries = await store.loadHistorySeries(source)
                if let last = fullSeries.last {
                    selectedYear = Calendar.current.component(.year, from: last.date)
                    selectedMonth = Calendar.current.component(.month, from: last.date)
                }
                isLoading = false
            }
        }
    }

    // MARK: - Subvistas

    @ViewBuilder
    private var ratesHistorySections: some View {
        Section("Fuente y Período") {
            Picker("Cotización", selection: $source) {
                ForEach(HistorySource.allCases) { s in
                    Text(s.title).tag(s)
                }
            }
            .pickerStyle(.segmented)

            if !useMonthFilter {
                Picker("Rango", selection: $quickRange) {
                    ForEach(HistoryQuickRange.allCases) { r in
                        Text(r.label).tag(r)
                    }
                }
                .pickerStyle(.segmented)
            }

            Toggle("Filtrar Mes a Mes", isOn: $useMonthFilter)

            if useMonthFilter {
                Picker("Año", selection: $selectedYear) {
                    ForEach(availableYears, id: \.self) { y in
                        Text(String(y)).tag(y)
                    }
                }
                Picker("Mes", selection: $selectedMonth) {
                    ForEach(1...12, id: \.self) { m in
                        Text(monthNames[m - 1]).tag(m)
                    }
                }
            }
        }

        Section("Evolución Cambiaria") {
            if isLoading {
                HStack {
                    Spacer()
                    ProgressView("Consultando histórico...")
                    Spacer()
                }
                .padding(.vertical, 28)
            } else if filteredPoints.count < 2 {
                Text("No hay suficientes registros para este período.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                let firstVal = filteredPoints.first!.value
                let lastVal = filteredPoints.last!.value
                let varPct = ((lastVal - firstVal) / firstVal) * 100.0

                // Cálculo estricto del dominio Y dinámico para apreciar con nitidez las diferencias día a día
                let rawValues = filteredPoints.map(\.value)
                let minV = rawValues.min() ?? firstVal
                let maxV = rawValues.max() ?? lastVal
                let span = max(maxV - minV, minV * 0.008)
                let yMin = max(0, minV - span * 0.15)
                let yMax = maxV + span * 0.15

                VStack(alignment: .leading, spacing: 4) {
                    if let activePt = selectedPoint {
                        let df = DateFormatter()
                        let _ = (df.dateFormat = "dd/MM/yyyy")
                        let idx = filteredPoints.firstIndex(where: { $0.id == activePt.id }) ?? 0
                        let dailyDelta: String = {
                            guard idx > 0 else { return "" }
                            let prev = filteredPoints[idx - 1].value
                            let dPct = ((activePt.value - prev) / prev) * 100.0
                            return " (\(dPct >= 0 ? "+" : "")\(String(format: "%.2f", dPct))% diario)"
                        }()
                        Text("Fecha: \(df.string(from: activePt.date))\(dailyDelta)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(ValoFormat.bs(activePt.value))
                            .font(.title2.weight(.heavy).monospacedDigit())
                            .foregroundStyle(.blue)
                    } else {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Cierre del período")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(ValoFormat.bs(lastVal))
                                    .font(.title2.weight(.heavy).monospacedDigit())
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(varPct >= 0 ? "+" : "")\(String(format: "%.2f", varPct))%")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(varPct >= 0 ? .green : .red)
                                Text("Apertura: \(ValoFormat.bs(firstVal, maxDecimals: 2))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(.top, 4)

                Chart(filteredPoints) { pt in
                    AreaMark(
                        x: .value("Fecha", pt.date),
                        yStart: .value("Base", yMin),
                        yEnd: .value("Bs", pt.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.blue.opacity(0.28), Color.blue.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Fecha", pt.date),
                        y: .value("Bs", pt.value)
                    )
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 2.4))

                    if let sel = selectedPoint, sel.id == pt.id {
                        RuleMark(x: .value("Día", sel.date))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        PointMark(
                            x: .value("Día", sel.date),
                            y: .value("Bs", sel.value)
                        )
                        .foregroundStyle(.blue)
                        .symbolSize(60)
                    }
                }
                .chartYScale(domain: yMin...yMax)
                .clipped()
                .chartXSelection(value: $selectedChartDate)
                .sensoryFeedback(.selection, trigger: selectedPoint?.id)
                .frame(height: 220)
                .padding(.vertical, 6)
            }
        }
    }

    @ViewBuilder
    private var savedCalculationsSection: some View {
        Section {
            if store.calcHistory.isEmpty {
                ContentUnavailableView(
                    "Sin cálculos guardados",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Evalúa una operación (=) o copia un monto en la Calculadora para registrarlo aquí.")
                )
            } else {
                ForEach(store.calcHistory) { item in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(item.option.shortTitle)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.14), in: Capsule())
                                .foregroundStyle(.blue)
                            Text(item.dateText)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(ValoFormat.bs(item.rateValue))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        HStack {
                            Text("\(item.option.symbol)\(ValoFormat.simple(item.divisaTotal))")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                            Spacer()
                            Text(ValoFormat.bs(item.bsTotal, maxDecimals: 2))
                                .font(.headline.weight(.heavy).monospacedDigit())
                                .foregroundStyle(.green)
                        }

                        // Dos botones simétricos 50/50 de ancho fijo e iconos perfectamente visibles
                        HStack(spacing: 10) {
                            ValoSecondaryButton(title: "Copiar Bs", systemImage: "doc.on.clipboard") {
                                let bankStr = ValoFormat.bankAmount(item.bsTotal)
                                UIPasteboard.general.string = bankStr
                                store.triggerSuccessHaptic()
                                store.showToast("Copiado: \(bankStr)")
                            }

                            ValoPrimaryButton(title: "Cargar", systemImage: "arrow.uturn.backward") {
                                store.reloadHistoryItem(item)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onDelete { offsets in
                    store.deleteHistoryItems(at: offsets)
                }
            }
        } header: {
            Text("Conversiones Guardadas (\(store.calcHistory.count))")
        }
    }
}
