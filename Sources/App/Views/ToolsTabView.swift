import SwiftUI
import Charts

struct ToolsTabView: View {
    @Bindable var store: ValoStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    CompactRatesHeaderRow(store: store)
                }

                Section("Cobros y Pagos") {
                    NavigationLink {
                        PagoMovilToolView(store: store)
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBox(systemName: "iphone.gen3.radiowaves.left.and.right", color: .blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Datos de Pago Móvil")
                                    .font(.body.weight(.semibold))
                                Text("27 bancos afiliados • Compartir con o sin monto")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(store.pmAccounts.count)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink {
                        MixedChangeToolView(store: store)
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBox(systemName: "banknote.fill", color: .orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Calculadora de Vuelto Mixto")
                                    .font(.body.weight(.semibold))
                                Text("Combina billetes en $ y resto exacto en Pago Móvil")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Compras y Análisis") {
                    NavigationLink {
                        PriceComparatorToolView(store: store)
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBox(systemName: "scalemass.fill", color: .green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Comparador de Precios")
                                    .font(.body.weight(.semibold))
                                Text("Oferta en Divisas/USDT vs Dólar BCV, Euro BCV o Bs")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    NavigationLink {
                        ShoppingListToolView(store: store)
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBox(systemName: "cart.fill", color: .purple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Lista de Compras y Presupuesto")
                                    .font(.body.weight(.semibold))
                                Text("Suma artículos en vivo con control de presupuesto")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(store.shopping.items.count)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink {
                        ProjectionToolView(store: store)
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBox(systemName: "chart.line.uptrend.xyaxis", color: .indigo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Proyección Cambiaria e Inflación")
                                    .font(.body.weight(.semibold))
                                Text("Simula depreciación futura con gráfica Swift Charts")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Herramientas")
        }
    }
}

// MARK: - Herramienta 2: Comparador de Precios

enum CompModeB: String, CaseIterable, Identifiable {
    case usdBcv = "Dólar BCV"
    case eurBcv = "Euro BCV"
    case bsDirecto = "Monto Bs"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .usdBcv: return "$"
        case .eurBcv: return "€"
        case .bsDirecto: return "Bs"
        }
    }
}

struct PriceComparatorToolView: View {
    @Bindable var store: ValoStore
    @State private var ofertaAText: String = ""
    @State private var ofertaBText: String = ""
    @State private var modeB: CompModeB = .usdBcv

    var body: some View {
        let valA = MathEvaluator.evaluate(ofertaAText)
        let valB = MathEvaluator.evaluate(ofertaBText)
        let usdBcv = store.activeUsdRate
        let eurBcv = store.activeEurRate
        let usdt = store.snapshot.usdtP2p > 0 ? store.snapshot.usdtP2p : usdBcv

        let bsB: Double = {
            switch modeB {
            case .usdBcv: return valB * usdBcv
            case .eurBcv: return valB * eurBcv
            case .bsDirecto: return valB
            }
        }()
        let realUsdtB = usdt > 0 ? (bsB / usdt) : 0

        List {
            Section("Oferta A — Pago en Divisas / USDT") {
                HStack {
                    Text("Precio en Divisas ($)")
                    Spacer()
                    TextField("Ej. 100", text: $ofertaAText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.headline.monospacedDigit())
                }
            }

            Section {
                Picker("Referencia Oficial", selection: $modeB) {
                    ForEach(CompModeB.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Precio (\(modeB.symbol))")
                    Spacer()
                    TextField("Ej. 120", text: $ofertaBText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.headline.monospacedDigit())
                }
            } header: {
                Text("Oferta B — Pago en Bolívares")
            } footer: {
                Text("Desembolso en banco: \(ValoFormat.bs(bsB, maxDecimals: 2))")
            }

            Section("Análisis y Veredicto") {
                if valA > 0 && valB > 0 && usdt > 0 {
                    let diffUsd = abs(valA - realUsdtB)
                    let diffBs = diffUsd * usdt
                    let pct = (diffUsd / max(valA, realUsdtB)) * 100.0
                    let convieneB = realUsdtB < valA - 0.02

                    VStack(alignment: .leading, spacing: 6) {
                        Label(
                            abs(valA - realUsdtB) <= 0.02
                                ? "Ambas ofertas cuestan lo mismo"
                                : (convieneB ? "Te conviene pagar en Bolívares (Oferta B)" : "Te conviene pagar en Divisas (Oferta A)"),
                            systemImage: convieneB ? "building.columns.fill" : "dollarsign.circle.fill"
                        )
                        .font(.headline)
                        .foregroundStyle(convieneB ? .blue : .green)

                        Text("Ahorro real estimado: $\(ValoFormat.simple(diffUsd)) (\(ValoFormat.bs(diffBs, maxDecimals: 2)) • \(String(format: "%.1f", pct))%)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)

                    LabeledContent("Costo real Oferta B (USDT)", value: "$\(ValoFormat.simple(realUsdtB))")
                } else {
                    Text("Ingresa ambos montos para calcular cuál opción representa menor costo real.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if valA > 0 && usdt > 0 {
                    let maxBs = valA * usdt
                    let breakevenText: String = {
                        switch modeB {
                        case .usdBcv: return usdBcv > 0 ? "Máx. $\(ValoFormat.simple(maxBs / usdBcv)) BCV" : "--"
                        case .eurBcv: return eurBcv > 0 ? "Máx. €\(ValoFormat.simple(maxBs / eurBcv)) BCV" : "--"
                        case .bsDirecto: return "Máx. \(ValoFormat.bs(maxBs, maxDecimals: 2))"
                        }
                    }()
                    LabeledContent("Punto de equilibrio", value: breakevenText)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Comparador")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Herramienta 3: Calculadora de Vuelto Mixto

struct MixedChangeToolView: View {
    @Bindable var store: ValoStore
    @State private var rateMode: RateOption = .dolar
    @State private var totalUsdText: String = ""
    @State private var totalBsText: String = ""
    @State private var receivedUsdText: String = ""
    @State private var receivedBsText: String = ""
    @State private var giveCashUsdText: String = "0"

    private var activeRate: Double {
        switch rateMode {
        case .promedio: return store.promedioRate
        case .usdt: return store.snapshot.usdtP2p
        default: return store.activeUsdRate
        }
    }

    var body: some View {
        let rate = activeRate
        let billUsd = MathEvaluator.evaluate(totalUsdText)
        let recUsd = MathEvaluator.evaluate(receivedUsdText)
        let recBs = MathEvaluator.evaluate(receivedBsText)
        let totalReceivedUsd = recUsd + (rate > 0 ? recBs / rate : 0)
        let changeUsd = totalReceivedUsd - billUsd
        let giveCashUsd = MathEvaluator.evaluate(giveCashUsdText)
        let remainderUsd = max(0, changeUsd - giveCashUsd)
        let remainderBs = remainderUsd * rate

        List {
            Section("Tasa y Total de la Cuenta") {
                Picker("Tasa", selection: $rateMode) {
                    Text("💵 BCV").tag(RateOption.dolar)
                    Text("⚖️ Promedio").tag(RateOption.promedio)
                    Text("🪙 USDT").tag(RateOption.usdt)
                }
                .pickerStyle(.segmented)
                .onChange(of: rateMode) { _, _ in
                    if billUsd > 0 && rate > 0 {
                        totalBsText = ValoFormat.bankAmount(billUsd * activeRate)
                    }
                }

                HStack {
                    Text("Cuenta en USD ($)")
                    Spacer()
                    TextField("13,50", text: Binding(
                        get: { totalUsdText },
                        set: { val in
                            totalUsdText = val
                            let n = MathEvaluator.evaluate(val)
                            totalBsText = (n > 0 && rate > 0) ? ValoFormat.bankAmount(n * rate) : ""
                        }
                    ))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.headline.monospacedDigit())
                }

                HStack {
                    Text("Cuenta en Bolívares (Bs)")
                    Spacer()
                    TextField("0,00", text: Binding(
                        get: { totalBsText },
                        set: { val in
                            totalBsText = val
                            let n = MathEvaluator.evaluate(val)
                            totalUsdText = (n > 0 && rate > 0) ? ValoFormat.bankAmount(n / rate) : ""
                        }
                    ))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.headline.monospacedDigit())
                }
            }

            Section("Pago Entregado por el Cliente") {
                HStack {
                    Text("Billetes en USD ($)")
                    Spacer()
                    TextField("20", text: $receivedUsdText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.headline.monospacedDigit())
                }

                HStack(spacing: 8) {
                    ForEach([5, 10, 20, 50, 100], id: \.self) { bill in
                        Button("$\(bill)") {
                            receivedUsdText = "\(bill)"
                            store.triggerHaptic(.light)
                        }
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    Text("Pago adicional en Bs")
                    Spacer()
                    TextField("0,00", text: $receivedBsText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.body.monospacedDigit())
                }
            }

            Section("Desglose del Vuelto") {
                if changeUsd < -0.005 && (billUsd > 0 || totalReceivedUsd > 0) {
                    let missingUsd = abs(changeUsd)
                    LabeledContent("Falta por cobrar") {
                        Text("$\(ValoFormat.simple(missingUsd)) (\(ValoFormat.bs(missingUsd * rate, maxDecimals: 2)))")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.red)
                    }
                } else {
                    LabeledContent("Vuelto total equivalente") {
                        Text("$\(ValoFormat.simple(max(0, changeUsd))) (\(ValoFormat.bs(max(0, changeUsd) * rate, maxDecimals: 2)))")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.green)
                    }

                    HStack {
                        Text("Efectivo en $ que darás")
                        Spacer()
                        TextField("0", text: $giveCashUsdText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.headline.monospacedDigit())
                    }

                    HStack(spacing: 8) {
                        ForEach([0, 1, 5, 10, 20], id: \.self) { cash in
                            Button("$\(cash)") {
                                giveCashUsdText = "\(cash)"
                                store.triggerHaptic(.light)
                            }
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Resto por Pago Móvil")
                                .font(.subheadline.weight(.semibold))
                            Text("$\(ValoFormat.simple(remainderUsd)) restantes")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(ValoFormat.bs(remainderBs, maxDecimals: 2))
                            .font(.title3.weight(.heavy).monospacedDigit())
                            .foregroundStyle(.blue)
                    }

                    Button {
                        guard remainderBs > 0 else { return }
                        let str = ValoFormat.bankAmount(remainderBs)
                        UIPasteboard.general.string = str
                        store.triggerSuccessHaptic()
                        store.showToast("Monto \(str) copiado para Pago Móvil")
                    } label: {
                        Label("Copiar monto Bs (\(ValoFormat.bankAmount(remainderBs)))", systemImage: "doc.on.clipboard")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(remainderBs <= 0)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Vuelto Mixto")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Herramienta 4: Lista de Compras y Presupuesto

struct ShoppingListToolView: View {
    @Bindable var store: ValoStore
    @State private var itemName: String = ""
    @State private var itemPriceText: String = ""
    @State private var itemCurrency: ShoppingItemCurrency = .divisa
    @State private var itemQty: Int = 1

    private var listRate: Double {
        switch store.shopping.rateOption {
        case .euro: return store.activeEurRate
        case .promedio: return store.promedioRate
        case .usdt: return store.snapshot.usdtP2p
        default: return store.activeUsdRate
        }
    }

    private var symbol: String {
        store.shopping.rateOption == .euro ? "€" : "$"
    }

    private var totals: (divisa: Double, bs: Double) {
        let r = listRate
        var dTotal = 0.0
        var bTotal = 0.0
        for item in store.shopping.items {
            let q = Double(max(1, item.qty))
            if item.currency == .bs {
                let b = item.price * q
                bTotal += b
                dTotal += r > 0 ? (b / r) : 0
            } else {
                let d = item.price * q
                dTotal += d
                bTotal += d * r
            }
        }
        return (dTotal, bTotal)
    }

    var body: some View {
        let currentTotals = totals
        let maxBudget = MathEvaluator.evaluate(store.shopping.budgetText)

        List {
            Section("Tasa y Presupuesto") {
                Picker("Tasa", selection: Binding(
                    get: { store.shopping.rateOption },
                    set: { store.shopping.rateOption = $0; store.persistShopping() }
                )) {
                    Text("💵 BCV").tag(RateOption.dolar)
                    Text("💶 EUR").tag(RateOption.euro)
                    Text("⚖️ Prom").tag(RateOption.promedio)
                    Text("🪙 USDT").tag(RateOption.usdt)
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Presupuesto máx. (\(symbol))")
                    Spacer()
                    TextField("Opcional (ej. 50)", text: Binding(
                        get: { store.shopping.budgetText },
                        set: { store.shopping.budgetText = $0; store.persistShopping() }
                    ))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.body.weight(.semibold).monospacedDigit())
                }

                if maxBudget > 0 {
                    let progress = min(1.0, currentTotals.divisa / maxBudget)
                    let exceeded = currentTotals.divisa > maxBudget
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: progress)
                            .tint(exceeded ? .red : (progress > 0.85 ? .orange : .green))
                        Text(
                            exceeded
                                ? "⚠️ Excedido por \(symbol)\(ValoFormat.simple(currentTotals.divisa - maxBudget))"
                                : "Disponible: \(symbol)\(ValoFormat.simple(maxBudget - currentTotals.divisa))"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(exceeded ? .red : .secondary)
                    }
                }
            }

            Section("Añadir Artículo") {
                TextField("Nombre opcional (ej. Café, Harina...)", text: $itemName)

                HStack {
                    TextField("Precio unitario", text: $itemPriceText)
                        .keyboardType(.decimalPad)
                        .font(.body.weight(.semibold).monospacedDigit())

                    Picker("Moneda", selection: $itemCurrency) {
                        ForEach(ShoppingItemCurrency.allCases) { c in
                            Text(c.label).tag(c)
                        }
                    }
                    .labelsHidden()
                }

                Stepper("Cantidad: \(itemQty)", value: $itemQty, in: 1...999)

                Button {
                    addItem()
                } label: {
                    Label("Agregar a la lista", systemImage: "plus.circle.fill")
                        .fontWeight(.bold)
                }
                .disabled(MathEvaluator.evaluate(itemPriceText) <= 0)
            }

            Section("Artículos (\(store.shopping.items.count))") {
                if store.shopping.items.isEmpty {
                    Text("Tu lista está vacía.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(store.shopping.items.enumerated()), id: \.element.id) { index, item in
                        let q = Double(max(1, item.qty))
                        let subDiv = item.currency == .bs ? (listRate > 0 ? (item.price * q) / listRate : 0) : (item.price * q)
                        let subBs = item.currency == .bs ? (item.price * q) : (item.price * q * listRate)

                        HStack(spacing: 10) {
                            Button {
                                store.shopping.items[index].done.toggle()
                                store.persistShopping()
                            } label: {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.done ? .green : .secondary)
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name.isEmpty ? "Artículo #\(index + 1)" : item.name)
                                    .font(.subheadline.weight(.semibold))
                                    .strikethrough(item.done)
                                Text("x\(item.qty) • \(symbol)\(ValoFormat.simple(subDiv)) • \(ValoFormat.bs(subBs, maxDecimals: 2))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Stepper("", value: Binding(
                                get: { store.shopping.items[index].qty },
                                set: { store.shopping.items[index].qty = $0; store.persistShopping() }
                            ), in: 1...999)
                            .labelsHidden()
                        }
                    }
                    .onDelete { offsets in
                        store.shopping.items.remove(atOffsets: offsets)
                        store.persistShopping()
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Compras")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !store.shopping.items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Vaciar", role: .destructive) {
                        store.shopping.items.removeAll()
                        store.persistShopping()
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Total: \(symbol)\(ValoFormat.simple(currentTotals.divisa))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(ValoFormat.bs(currentTotals.bs, maxDecimals: 2))
                        .font(.title3.weight(.heavy).monospacedDigit())
                }
                Spacer()
                Button {
                    guard currentTotals.bs > 0 else { return }
                    let str = ValoFormat.bankAmount(currentTotals.bs)
                    UIPasteboard.general.string = str
                    store.triggerSuccessHaptic()
                    store.showToast("Total \(str) copiado")
                } label: {
                    Label("Copiar Bs", systemImage: "doc.on.clipboard")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
                .disabled(currentTotals.bs <= 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial)
        }
    }

    private func addItem() {
        let p = MathEvaluator.evaluate(itemPriceText)
        guard p > 0 else { return }
        let newItem = ShoppingItem(
            id: UUID().uuidString,
            name: itemName.trimmingCharacters(in: .whitespacesAndNewlines),
            price: p,
            currency: itemCurrency,
            qty: itemQty,
            done: false
        )
        store.shopping.items.append(newItem)
        store.persistShopping()
        itemName = ""
        itemPriceText = ""
        itemQty = 1
        store.triggerHaptic(.light)
    }
}

// MARK: - Herramienta 5: Proyección Cambiaria e Inflación con Swift Charts

enum ProjectionPace: String, CaseIterable, Identifiable {
    case trend = "BCV Real"
    case conservative = "Conservador"
    case accelerated = "Acelerado"
    case custom = "Manual"
    var id: String { rawValue }
}

struct ProjectionChartItem: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
    let isProjected: Bool
}

struct ProjectionToolView: View {
    @Bindable var store: ValoStore
    @State private var horizonDays: Int = 30
    @State private var pace: ProjectionPace = .trend
    @State private var baselineDays: Int = 30
    @State private var customPctText: String = "5,0"
    @State private var historySeries: [HistoricalPoint] = []

    private var realMonthlyPacePct: Double {
        guard historySeries.count >= 2 else { return 3.5 }
        let maxDate = historySeries.last!.date
        let cutoff = Calendar.current.date(byAdding: .day, value: -baselineDays, to: maxDate) ?? maxDate
        let window = historySeries.filter { $0.date >= cutoff }
        guard window.count >= 2 else { return 3.5 }
        let first = window.first!.value
        let last = window.last!.value
        let days = max(1.0, window.last!.date.timeIntervalSince(window.first!.date) / 86_400.0)
        let factor = last / first
        return max(0, (pow(factor, 30.0 / days) - 1.0) * 100.0)
    }

    private var monthlyPctUsed: Double {
        switch pace {
        case .trend: return realMonthlyPacePct
        case .conservative: return 3.0
        case .accelerated: return 8.0
        case .custom: return max(0, MathEvaluator.evaluate(customPctText))
        }
    }

    var body: some View {
        let baseRate = store.effectiveConverterRate > 0 ? store.effectiveConverterRate : max(store.activeUsdRate, 1)
        let factor = pow(1.0 + (monthlyPctUsed / 100.0), Double(horizonDays) / 30.0)
        let projectedRate = baseRate * factor
        let varPct = (factor - 1.0) * 100.0
        let purchasingLoss = (1.0 - (1.0 / factor)) * 100.0
        let refDivisa = max(MathEvaluator.evaluate(store.divisaInput), 100.0)

        List {
            Section("Horizonte y Escenario") {
                Picker("Plazo", selection: $horizonDays) {
                    Text("7D").tag(7)
                    Text("15D").tag(15)
                    Text("30D").tag(30)
                    Text("60D").tag(60)
                    Text("90D").tag(90)
                }
                .pickerStyle(.segmented)

                Picker("Escenario", selection: $pace) {
                    ForEach(ProjectionPace.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .pickerStyle(.segmented)

                if pace == .trend {
                    Picker("Base histórica BCV", selection: $baselineDays) {
                        Text("30D").tag(30)
                        Text("60D").tag(60)
                        Text("90D").tag(90)
                        Text("180D").tag(180)
                        Text("1A").tag(365)
                    }
                    LabeledContent("Ritmo mensual detectado", value: "+\(String(format: "%.1f", realMonthlyPacePct))%/mes")
                } else if pace == .custom {
                    HStack {
                        Text("Variación mensual (%)")
                        Spacer()
                        TextField("5,0", text: $customPctText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.headline.monospacedDigit())
                    }
                }
            }

            Section("Estimación al Vencimiento (+\(horizonDays) días)") {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tasa Proyectada")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(ValoFormat.bs(projectedRate, maxDecimals: 2))
                            .font(.title2.weight(.heavy).monospacedDigit())
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("+\(String(format: "%.2f", varPct))%")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.orange.opacity(0.16), in: Capsule())
                            .foregroundStyle(.orange)
                        Text("Poder adq.: −\(String(format: "%.1f", purchasingLoss))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.red)
                    }
                }

                LabeledContent("Hoy (\(ValoFormat.simple(refDivisa)) USD)", value: ValoFormat.bs(refDivisa * baseRate, maxDecimals: 2))
                LabeledContent("En \(horizonDays) días", value: ValoFormat.bs(refDivisa * projectedRate, maxDecimals: 2))
            }

            Section("Curva Histórica + Proyección") {
                let items = buildChartItems(baseRate: baseRate, factor: factor)
                Chart(items) { pt in
                    if pt.isProjected {
                        LineMark(
                            x: .value("Fecha", pt.date),
                            y: .value("Tasa", pt.value),
                            series: .value("Serie", "Proyectada")
                        )
                        .foregroundStyle(.orange)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, dash: [5, 4]))
                    } else {
                        LineMark(
                            x: .value("Fecha", pt.date),
                            y: .value("Tasa", pt.value),
                            series: .value("Serie", "Histórica")
                        )
                        .foregroundStyle(.blue)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 200)
                .padding(.vertical, 6)

                Button {
                    store.activeOption = .propia
                    store.onCustomRateEdited(ValoFormat.bankAmount(projectedRate))
                    store.selectedTab = .calculator
                    store.showToast("Tasa proyectada cargada en Calculadora")
                } label: {
                    Label("Simular esta tasa en la Calculadora", systemImage: "sparkles")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Proyección")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            historySeries = await store.loadHistorySeries(.dolarBcv)
        }
    }

    private func buildChartItems(baseRate: Double, factor: Double) -> [ProjectionChartItem] {
        var result: [ProjectionChartItem] = []
        let now = Date()
        if historySeries.count >= 2 {
            let maxD = historySeries.last!.date
            let cutoff = Calendar.current.date(byAdding: .day, value: -min(baselineDays, 60), to: maxD) ?? maxD
            let recent = historySeries.filter { $0.date >= cutoff }
            for p in recent {
                result.append(ProjectionChartItem(date: p.date, value: p.value, isProjected: false))
            }
        } else {
            let start = Calendar.current.date(byAdding: .day, value: -20, to: now) ?? now
            result.append(ProjectionChartItem(date: start, value: baseRate * 0.96, isProjected: false))
            result.append(ProjectionChartItem(date: now, value: baseRate, isProjected: false))
        }

        let anchorDate = result.last?.date ?? now
        let anchorValue = result.last?.value ?? baseRate
        result.append(ProjectionChartItem(date: anchorDate, value: anchorValue, isProjected: true))

        for step in 1...5 {
            let frac = Double(step) / 5.0
            let stepDays = Int(round(Double(horizonDays) * frac))
            let d = Calendar.current.date(byAdding: .day, value: stepDays, to: anchorDate) ?? anchorDate
            let val = anchorValue * pow(factor, frac)
            result.append(ProjectionChartItem(date: d, value: val, isProjected: true))
        }
        return result
    }
}
