import SwiftUI
import Charts

struct ToolsTabView: View {
    @Bindable var store: ValoStore

    var body: some View {
        NavigationStack {
            List {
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
                        ShoppingHubToolView(store: store)
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBox(systemName: "barcode.viewfinder", color: .purple)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("Mercado y Lista de Compras")
                                        .font(.body.weight(.semibold))
                                    Text("PRO · Beta")
                                        .font(.caption2.weight(.heavy))
                                        .foregroundStyle(.orange)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.16), in: Capsule())
                                }
                                Text("Escáner EAN, comparador de 28+ comercios y presupuesto")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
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
    case usdBcv = "USD BCV"
    case eurBcv = "EUR BCV"
    case promedio = "Promedio"
    case propia = "Propia"
    case bsDirecto = "Monto Bs"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .usdBcv, .promedio, .propia: return "$"
        case .eurBcv: return "€"
        case .bsDirecto: return "Bs"
        }
    }
}

struct PriceComparatorToolView: View {
    @Bindable var store: ValoStore
    @FocusState private var isInputFocused: Bool
    @State private var ofertaAText: String = ""
    @State private var ofertaBText: String = ""
    @State private var modeB: CompModeB = .usdBcv
    @State private var customRateBText: String = ""

    var body: some View {
        let valA = MathEvaluator.evaluate(ofertaAText)
        let valB = MathEvaluator.evaluate(ofertaBText)
        let usdBcv = store.activeUsdRate
        let eurBcv = store.activeEurRate
        let promRate = store.promedioRate
        let typedCustomB = MathEvaluator.evaluate(customRateBText)
        let fallbackCustom = MathEvaluator.evaluate(store.customRateText)
        let customRateB = typedCustomB > 0 ? typedCustomB : (fallbackCustom > 0 ? fallbackCustom : usdBcv)
        let usdt = store.snapshot.usdtP2p > 0 ? store.snapshot.usdtP2p : usdBcv

        let bsB: Double = {
            switch modeB {
            case .usdBcv: return valB * usdBcv
            case .eurBcv: return valB * eurBcv
            case .promedio: return valB * promRate
            case .propia: return valB * customRateB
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
                        .focused($isInputFocused)
                }
            }

            Section {
                Picker("Referencia", selection: $modeB) {
                    ForEach(CompModeB.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.menu)

                if modeB == .propia {
                    HStack {
                        Text("Tasa personalizada (Bs)")
                        Spacer()
                        TextField("Ej. 980,00", text: $customRateBText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.headline.monospacedDigit())
                            .focused($isInputFocused)
                    }
                }

                HStack {
                    Text("Precio (\(modeB.symbol))")
                    Spacer()
                    TextField("Ej. 120", text: $ofertaBText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.headline.monospacedDigit())
                        .focused($isInputFocused)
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
                        case .promedio: return promRate > 0 ? "Máx. $\(ValoFormat.simple(maxBs / promRate)) Prom." : "--"
                        case .propia: return customRateB > 0 ? "Máx. $\(ValoFormat.simple(maxBs / customRateB)) Propia" : "--"
                        case .bsDirecto: return "Máx. \(ValoFormat.bs(maxBs, maxDecimals: 2))"
                        }
                    }()
                    LabeledContent("Punto de equilibrio", value: breakevenText)
                }

                if valA > 0 && valB > 0 && usdt > 0 {
                    let diffUsd = abs(valA - realUsdtB)
                    let diffBs = diffUsd * usdt
                    let convieneB = realUsdtB < valA - 0.02
                    HStack(spacing: 8) {
                        ValoSecondaryButton(title: "Copiar comparativa", systemImage: "doc.on.clipboard") {
                            isInputFocused = false
                            let veredicto = abs(valA - realUsdtB) <= 0.02
                                ? "Empate técnico"
                                : (convieneB ? "Conviene pagar en Bolívares (Oferta B)" : "Conviene pagar en Divisas (Oferta A)")
                            let summary = "Comparativa Valo:\n\(veredicto)\nAhorro real: $\(ValoFormat.simple(diffUsd)) (\(ValoFormat.bs(diffBs, maxDecimals: 2)))"
                            UIPasteboard.general.string = summary
                            store.triggerSuccessHaptic()
                            store.showToast("Comparativa copiada")
                        }

                        ValoSecondaryButton(title: "Borrar", systemImage: "trash", isDestructive: true) {
                            isInputFocused = false
                            ofertaAText = ""
                            ofertaBText = ""
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .onAppear {
            if customRateBText.isEmpty && !store.customRateText.isEmpty {
                customRateBText = store.customRateText
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Comparador")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isInputFocused {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { isInputFocused = false }
                        .fontWeight(.bold)
                }
            }
        }
    }
}

// MARK: - Herramienta 3: Calculadora de Vuelto Mixto

struct MixedChangeToolView: View {
    @Bindable var store: ValoStore
    @FocusState private var isInputFocused: Bool
    @State private var rateMode: RateOption = .dolar
    @State private var customRateText: String = ""
    @State private var totalUsdText: String = ""
    @State private var totalBsText: String = ""
    @State private var receivedUsdText: String = ""
    @State private var receivedBsText: String = ""
    @State private var giveCashUsdText: String = "0"

    private var activeRate: Double {
        switch rateMode {
        case .euro: return store.activeEurRate
        case .promedio: return store.promedioRate
        case .usdt: return store.snapshot.usdtP2p
        case .propia:
            let typed = MathEvaluator.evaluate(customRateText)
            if typed > 0 { return typed }
            let globalCustom = MathEvaluator.evaluate(store.customRateText)
            return globalCustom > 0 ? globalCustom : store.activeUsdRate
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
                    Text("BCV").tag(RateOption.dolar)
                    Text("EUR").tag(RateOption.euro)
                    Text("Prom").tag(RateOption.promedio)
                    Text("USDT").tag(RateOption.usdt)
                    Text("Propia").tag(RateOption.propia)
                }
                .pickerStyle(.segmented)
                .onChange(of: rateMode) { _, _ in
                    if rateMode == .propia && customRateText.isEmpty && !store.customRateText.isEmpty {
                        customRateText = store.customRateText
                    }
                    if billUsd > 0 && activeRate > 0 {
                        totalBsText = ValoFormat.bankAmount(billUsd * activeRate)
                    }
                }

                if rateMode == .propia {
                    HStack {
                        Text("Tasa personalizada (Bs)")
                        Spacer()
                        TextField("Ej. 960,00", text: Binding(
                            get: { customRateText },
                            set: { val in
                                customRateText = val
                                let r = activeRate
                                if billUsd > 0 && r > 0 {
                                    totalBsText = ValoFormat.bankAmount(billUsd * r)
                                }
                            }
                        ))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.headline.monospacedDigit())
                        .focused($isInputFocused)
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
                    .focused($isInputFocused)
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
                    .focused($isInputFocused)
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
                        .focused($isInputFocused)
                }

                HStack(spacing: 8) {
                    ForEach([5, 10, 20, 50, 100], id: \.self) { bill in
                        Button("$\(bill)") {
                            isInputFocused = false
                            receivedUsdText = "\(bill)"
                            store.triggerHaptic(.light)
                        }
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 32)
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
                        .focused($isInputFocused)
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
                            .focused($isInputFocused)
                    }

                    HStack(spacing: 8) {
                        ForEach([0, 1, 5, 10, 20], id: \.self) { cash in
                            Button("$\(cash)") {
                                isInputFocused = false
                                giveCashUsdText = "\(cash)"
                                store.triggerHaptic(.light)
                            }
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 32)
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

                    ValoPrimaryButton(
                        title: "Copiar monto Bs (\(ValoFormat.bankAmount(remainderBs)))",
                        systemImage: "doc.on.clipboard",
                        isDisabled: remainderBs <= 0
                    ) {
                        isInputFocused = false
                        let str = ValoFormat.bankAmount(remainderBs)
                        UIPasteboard.general.string = str
                        store.triggerSuccessHaptic()
                        store.showToast("Monto \(str) copiado para Pago Móvil")
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Vuelto Mixto")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isInputFocused {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { isInputFocused = false }
                        .fontWeight(.bold)
                }
            }
        }
    }
}

// MARK: - Herramienta 4: Lista de Compras y Presupuesto (100% Index-Safe por ID)

struct ShoppingListToolView: View {
    @Bindable var store: ValoStore
    @FocusState private var isInputFocused: Bool
    @State private var itemName: String = ""
    @State private var itemPriceText: String = ""
    @State private var itemCurrency: ShoppingItemCurrency = .divisa
    @State private var itemQty: Int = 1

    private var listRate: Double {
        switch store.shopping.rateOption {
        case .euro: return store.activeEurRate
        case .promedio: return store.promedioRate
        case .usdt: return store.snapshot.usdtP2p
        case .propia:
            let typed = MathEvaluator.evaluate(store.shopping.customRateText ?? "")
            if typed > 0 { return typed }
            let globalCustom = MathEvaluator.evaluate(store.customRateText)
            return globalCustom > 0 ? globalCustom : store.activeUsdRate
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
            // 1. Resumen de la Cuenta Integrado Nativamente en la Lista (sin barra cuadrada flotante sobre el teclado)
            Section("Total de la Cuenta") {
                VStack(spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Total en Bolívares")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text(ValoFormat.bs(currentTotals.bs, maxDecimals: 2))
                                .font(.system(size: 28, weight: .heavy, design: .rounded).monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("En Divisa")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("\(symbol)\(ValoFormat.simple(currentTotals.divisa))")
                                .font(.headline.weight(.bold).monospacedDigit())
                                .foregroundStyle(.blue)
                        }
                    }

                    Picker("Tasa", selection: Binding(
                        get: { store.shopping.rateOption },
                        set: { newOpt in
                            store.shopping.rateOption = newOpt
                            if newOpt == .propia && (store.shopping.customRateText ?? "").isEmpty && !store.customRateText.isEmpty {
                                store.shopping.customRateText = store.customRateText
                            }
                            store.persistShopping()
                        }
                    )) {
                        Text("BCV").tag(RateOption.dolar)
                        Text("EUR").tag(RateOption.euro)
                        Text("Prom").tag(RateOption.promedio)
                        Text("USDT").tag(RateOption.usdt)
                        Text("Propia").tag(RateOption.propia)
                    }
                    .pickerStyle(.segmented)

                    if store.shopping.rateOption == .propia {
                        HStack {
                            Text("Tasa personalizada (Bs)")
                                .font(.subheadline)
                            Spacer()
                            TextField("Ej. 975,00", text: Binding(
                                get: { store.shopping.customRateText ?? "" },
                                set: { store.shopping.customRateText = $0; store.persistShopping() }
                            ))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.body.weight(.bold).monospacedDigit())
                            .focused($isInputFocused)
                        }
                    }

                    HStack {
                        Text("Presupuesto máx. (\(symbol))")
                            .font(.subheadline)
                        Spacer()
                        TextField("Opcional (ej. 50)", text: Binding(
                            get: { store.shopping.budgetText },
                            set: { store.shopping.budgetText = $0; store.persistShopping() }
                        ))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.body.weight(.semibold).monospacedDigit())
                        .focused($isInputFocused)
                    }

                    if maxBudget > 0 {
                        let progress = min(1.0, currentTotals.divisa / maxBudget)
                        let exceeded = currentTotals.divisa > maxBudget
                        VStack(alignment: .leading, spacing: 5) {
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

                    if currentTotals.bs > 0 {
                        ValoPrimaryButton(
                            title: "Copiar Total en Bs (\(ValoFormat.bankAmount(currentTotals.bs)))",
                            systemImage: "doc.on.clipboard"
                        ) {
                            let str = ValoFormat.bankAmount(currentTotals.bs)
                            UIPasteboard.general.string = str
                            store.triggerSuccessHaptic()
                            store.showToast("Total \(str) copiado")
                        }

                        ValoSecondaryButton(
                            title: "Copiar resumen de lista",
                            systemImage: "list.clipboard"
                        ) {
                            let lines = store.shopping.items.map { it -> String in
                                let q = Double(max(1, it.qty))
                                let title = it.name.isEmpty ? "Producto" : it.name
                                let sub = it.currency == .bs ? ValoFormat.bs(it.price * q, maxDecimals: 2) : "\(symbol)\(ValoFormat.simple(it.price * q))"
                                return "• \(it.qty)x \(title) — \(sub)"
                            }
                            let full = (lines + ["", "Total: \(ValoFormat.bs(currentTotals.bs, maxDecimals: 2)) (\(symbol)\(ValoFormat.simple(currentTotals.divisa)))"]).joined(separator: "\n")
                            UIPasteboard.general.string = full
                            store.triggerSuccessHaptic()
                            store.showToast("Lista copiada al portapapeles")
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Añadir Artículo") {
                TextField("Nombre opcional (ej. Café, Harina...)", text: $itemName)
                    .focused($isInputFocused)

                HStack {
                    TextField("Precio unitario", text: $itemPriceText)
                        .keyboardType(.decimalPad)
                        .font(.body.weight(.semibold).monospacedDigit())
                        .focused($isInputFocused)

                    Picker("Moneda", selection: $itemCurrency) {
                        ForEach(ShoppingItemCurrency.allCases) { c in
                            Text(c.label).tag(c)
                        }
                    }
                    .labelsHidden()
                }

                Stepper("Cantidad: \(itemQty)", value: $itemQty, in: 1...999)

                ValoPrimaryButton(
                    title: "Agregar a la lista",
                    systemImage: "plus.circle.fill",
                    isDisabled: MathEvaluator.evaluate(itemPriceText) <= 0
                ) {
                    addItem()
                }
                .padding(.vertical, 2)
            }

            Section("Artículos (\(store.shopping.items.count))") {
                if store.shopping.items.isEmpty {
                    Text("Tu lista está vacía.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.shopping.items) { item in
                        let q = Double(max(1, item.qty))
                        let subDiv = item.currency == .bs ? (listRate > 0 ? (item.price * q) / listRate : 0) : (item.price * q)
                        let subBs = item.currency == .bs ? (item.price * q) : (item.price * q * listRate)
                        let displayTitle = item.name.isEmpty ? "Producto" : item.name

                        HStack(spacing: 10) {
                            Button {
                                toggleItemDone(id: item.id)
                            } label: {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.done ? .green : .secondary)
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(displayTitle)
                                    .font(.subheadline.weight(.semibold))
                                    .strikethrough(item.done)
                                Text("x\(item.qty) • \(symbol)\(ValoFormat.simple(subDiv)) • \(ValoFormat.bs(subBs, maxDecimals: 2))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            // Controles seguros por ID (sin indexación directa que pueda crashear al vaciar)
                            HStack(spacing: 6) {
                                Button {
                                    adjustItemQty(id: item.id, delta: -1)
                                } label: {
                                    Image(systemName: "minus")
                                        .font(.caption.weight(.bold))
                                        .frame(width: 28, height: 28)
                                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    adjustItemQty(id: item.id, delta: 1)
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.caption.weight(.bold))
                                        .frame(width: 28, height: 28)
                                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    deleteItem(id: item.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.red)
                                        .frame(width: 28, height: 28)
                                        .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteItem(id: item.id)
                            } label: {
                                Label("Eliminar", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if isInputFocused {
                    Button("Listo") { isInputFocused = false }
                        .fontWeight(.bold)
                }
                if !store.shopping.items.isEmpty {
                    Button("Vaciar", role: .destructive) {
                        isInputFocused = false
                        withAnimation(.snappy) {
                            store.shopping.items = []
                            store.persistShopping()
                        }
                    }
                }
            }
        }
    }

    private func addItem() {
        let p = MathEvaluator.evaluate(itemPriceText)
        guard p > 0 else { return }
        isInputFocused = false
        let autoIndex = store.shopping.items.count + 1
        let trimmedName = itemName.trimmingCharacters(in: .whitespacesAndNewlines)
        let newItem = ShoppingItem(
            id: UUID().uuidString,
            name: trimmedName.isEmpty ? "Artículo #\(autoIndex)" : trimmedName,
            price: p,
            currency: itemCurrency,
            qty: itemQty,
            done: false
        )
        withAnimation(.snappy) {
            store.shopping.items.append(newItem)
            store.persistShopping()
        }
        itemName = ""
        itemPriceText = ""
        itemQty = 1
        store.triggerHaptic(.light)
    }

    private func toggleItemDone(id: String) {
        guard let idx = store.shopping.items.firstIndex(where: { $0.id == id }) else { return }
        store.shopping.items[idx].done.toggle()
        store.persistShopping()
    }

    private func adjustItemQty(id: String, delta: Int) {
        guard let idx = store.shopping.items.firstIndex(where: { $0.id == id }) else { return }
        let next = store.shopping.items[idx].qty + delta
        if next >= 1 && next <= 999 {
            store.shopping.items[idx].qty = next
            store.persistShopping()
            store.triggerHaptic(.light)
        }
    }

    private func deleteItem(id: String) {
        withAnimation(.snappy) {
            store.shopping.items.removeAll { $0.id == id }
            store.persistShopping()
        }
    }
}

// MARK: - Herramienta 5: Proyección Cambiaria e Inflación (Tasa Base Real, Sin Auto-Multiplicación)

enum ProjectionBaseCurrency: String, CaseIterable, Identifiable {
    case dolarBcv = "Dólar BCV"
    case euroBcv = "Euro BCV"
    case usdt = "USDT P2P"
    var id: String { rawValue }
}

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
    @FocusState private var isInputFocused: Bool
    @State private var baseCurrency: ProjectionBaseCurrency = .dolarBcv
    @State private var horizonDays: Int = 30
    @State private var pace: ProjectionPace = .trend
    @State private var baselineDays: Int = 30
    @State private var customPctText: String = "5,0"
    @State private var historySeries: [HistoricalPoint] = []

    private var realBaseRate: Double {
        switch baseCurrency {
        case .dolarBcv:
            return store.activeUsdRate > 0 ? store.activeUsdRate : 1.0
        case .euroBcv:
            return store.activeEurRate > 0 ? store.activeEurRate : max(store.activeUsdRate, 1.0)
        case .usdt:
            return store.snapshot.usdtP2p > 0 ? store.snapshot.usdtP2p : max(store.activeUsdRate, 1.0)
        }
    }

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
        // Parte siempre de la tasa real oficial o P2P, jamás de customRate simulada
        let baseRate = realBaseRate
        let factor = pow(1.0 + (monthlyPctUsed / 100.0), Double(horizonDays) / 30.0)
        let projectedRate = baseRate * factor
        let varPct = (factor - 1.0) * 100.0
        let purchasingLoss = (1.0 - (1.0 / factor)) * 100.0
        let refDivisa = max(MathEvaluator.evaluate(store.divisaInput), 100.0)

        List {
            Section("Moneda Base y Escenario") {
                Picker("Referencia Base", selection: $baseCurrency) {
                    ForEach(ProjectionBaseCurrency.allCases) { bc in
                        Text(bc.rawValue).tag(bc)
                    }
                }
                .pickerStyle(.segmented)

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
                            .focused($isInputFocused)
                    }
                }
            }

            Section("Estimación al Vencimiento (+\(horizonDays) días)") {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tasa Proyectada (\(baseCurrency.rawValue))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(ValoFormat.bs(projectedRate, maxDecimals: 2))
                            .font(.title2.weight(.heavy).monospacedDigit())
                        Text("Base hoy: \(ValoFormat.bs(baseRate, maxDecimals: 2))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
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

                LabeledContent("Hoy (\(ValoFormat.simple(refDivisa)))", value: ValoFormat.bs(refDivisa * baseRate, maxDecimals: 2))
                LabeledContent("En \(horizonDays) días", value: ValoFormat.bs(refDivisa * projectedRate, maxDecimals: 2))
            }

            Section("Curva Histórica + Proyección") {
                let items = buildChartItems(baseRate: baseRate, factor: factor)
                let values = items.map(\.value)
                let minV = values.min() ?? 0
                let maxV = values.max() ?? 100
                let pad = max((maxV - minV) * 0.14, minV * 0.005)
                let yMin = max(0, minV - pad)
                let yMax = maxV + pad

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
                .chartYScale(domain: yMin...yMax)
                .clipped()
                .frame(height: 200)
                .padding(.vertical, 6)

                ValoPrimaryButton(
                    title: "Simular esta tasa en la Calculadora",
                    systemImage: "sparkles",
                    tint: .blue
                ) {
                    isInputFocused = false
                    store.activeOption = .propia
                    store.onCustomRateEdited(ValoFormat.bankAmount(projectedRate))
                    store.selectedTab = .calculator
                    store.showToast("Tasa proyectada (\(ValoFormat.simple(projectedRate))) cargada")
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Proyección")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isInputFocused {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { isInputFocused = false }
                        .fontWeight(.bold)
                }
            }
        }
        .task(id: baseCurrency) {
            let src: HistorySource = (baseCurrency == .euroBcv) ? .euroBcv : (baseCurrency == .usdt ? .paralelo : .dolarBcv)
            historySeries = await store.loadHistorySeries(src)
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
        let anchorValue = baseRate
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
