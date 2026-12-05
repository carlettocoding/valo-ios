import SwiftUI

enum CalcFieldFocus: Hashable {
    case divisa
    case bs
    case customRate
}

struct CalculatorTabView: View {
    @Bindable var store: ValoStore
    @FocusState private var focusedField: CalcFieldFocus?
    @State private var showHistoricalPicker: Bool = false

    var body: some View {
        NavigationStack {
            List {
                // 1. Módulo Unificado de Cotizaciones en Vivo (Cohesivo y con identidad cromática por divisa)
                Section {
                    VStack(spacing: 12) {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            stockRateTile(
                                title: "Dólar BCV",
                                icon: "dollarsign.circle.fill",
                                tint: .blue,
                                value: store.activeUsdRate
                            )
                            stockRateTile(
                                title: "Euro BCV",
                                icon: "eurosign.circle.fill",
                                tint: .indigo,
                                value: store.activeEurRate
                            )
                            stockRateTile(
                                title: "Promedio",
                                icon: "scalemass.fill",
                                tint: .teal,
                                value: store.promedioRate
                            )
                            stockRateTile(
                                title: "USDT P2P",
                                icon: "bitcoinsign.circle.fill",
                                tint: .green,
                                value: store.snapshot.usdtP2p
                            )
                        }

                        if (store.activeUsdRate > 0 && store.snapshot.usdtP2p > 0) ||
                           (store.activeEurRate > 0 && store.snapshot.usdtP2p > 0) {
                            Divider()

                            VStack(spacing: 8) {
                                if store.activeUsdRate > 0 && store.snapshot.usdtP2p > 0 {
                                    spreadRow(
                                        label: "USD BCV vs USDT",
                                        official: store.activeUsdRate,
                                        market: store.snapshot.usdtP2p,
                                        accent: .blue
                                    )
                                }

                                if store.activeEurRate > 0 && store.snapshot.usdtP2p > 0 {
                                    spreadRow(
                                        label: "EUR BCV vs USDT",
                                        official: store.activeEurRate,
                                        market: store.snapshot.usdtP2p,
                                        accent: .indigo
                                    )
                                }
                            }
                        }

                        if store.snapshot.hayTasaNueva && store.snapshot.tasaNuevaUsd > 0 {
                            Divider()
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 5) {
                                    Image(systemName: "sparkles")
                                        .foregroundStyle(.orange)
                                    Text("Nueva tasa BCV (\(store.snapshot.tasaNuevaFechaTexto))")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.orange)
                                }
                                Picker("Vigencia", selection: $store.dayMode) {
                                    Text("📅 Hoy (\(ValoFormat.simple(store.snapshot.bcvUsd)))").tag(RateDayMode.hoy)
                                    Text("✨ Nueva (\(ValoFormat.simple(store.snapshot.tasaNuevaUsd)))").tag(RateDayMode.nueva)
                                }
                                .pickerStyle(.segmented)
                                .onChange(of: store.dayMode) { _, _ in
                                    store.recalculateConverter()
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                } header: {
                    HStack(spacing: 6) {
                        Text("Cotizaciones en Vivo")
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(store.isSyncing ? "Actualizando..." : store.snapshot.lastUpdateText)
                            .font(.caption2)
                            .lineLimit(1)
                            .textCase(nil)
                    }
                }

                // 2. Selector de Tasa y Entradas Bidireccionales
                Section {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            ForEach([RateOption.dolar, .euro, .usdt]) { opt in
                                rateOptionPill(opt)
                            }
                        }
                        HStack(spacing: 6) {
                            ForEach([RateOption.promedio, .propia]) { opt in
                                rateOptionPill(opt)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    if store.activeOption == .propia {
                        HStack {
                            Text("Tasa Personalizada")
                                .font(.subheadline)
                            Spacer()
                            Text("Bs")
                                .foregroundStyle(.secondary)
                            TextField("0,00", text: Binding(
                                get: { store.customRateText },
                                set: { store.onCustomRateEdited($0) }
                            ))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.body.weight(.semibold).monospacedDigit())
                            .focused($focusedField, equals: .customRate)
                            .frame(maxWidth: 140)
                        }
                    }

                    // Campos Divisa ⇄ Bolívares
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.activeOption.inputLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                Text(store.activeOption.symbol)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                TextField("100", text: Binding(
                                    get: { store.divisaInput },
                                    set: { store.onDivisaEdited($0) }
                                ))
                                .keyboardType(.decimalPad)
                                .font(.title3.weight(.bold).monospacedDigit())
                                .focused($focusedField, equals: .divisa)
                            }
                        }

                        Image(systemName: "arrow.left.arrow.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)

                        VStack(alignment: .trailing, spacing: 3) {
                            Text("Bolívares (Bs)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                Text("Bs")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                TextField("0,00", text: Binding(
                                    get: { store.bsInput },
                                    set: { store.onBsEdited($0) }
                                ))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .font(.title3.weight(.bold).monospacedDigit())
                                .focused($focusedField, equals: .bs)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    // Barra integrada de operadores matemáticos (evita UITextEffectsWindow de ToolbarItemGroup que bloquea AssistiveTouch)
                    HStack(spacing: 6) {
                        ForEach(["+", "−", "×", "÷", "(", ")"], id: \.self) { op in
                            Button {
                                appendOperator(op)
                                store.triggerHaptic(.light)
                            } label: {
                                Text(op)
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .foregroundStyle(.primary)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            evaluateActiveField()
                            store.triggerHaptic(.medium)
                        } label: {
                            Text("=")
                                .font(.subheadline.weight(.heavy))
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(Color.blue, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        if focusedField != nil {
                            Button {
                                evaluateActiveField()
                                focusedField = nil
                                KeyboardHelper.dismiss()
                            } label: {
                                Image(systemName: "keyboard.chevron.compact.down")
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 36, height: 34)
                                    .background(Color.blue.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .foregroundStyle(.blue)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)

                    // Montos rápidos
                    HStack(spacing: 8) {
                        ForEach([10, 20, 50, 100, 200], id: \.self) { amt in
                            Button {
                                focusedField = nil
                                KeyboardHelper.dismiss()
                                store.onDivisaEdited("\(amt)")
                                store.triggerHaptic(.light)
                            } label: {
                                Text("\(store.activeOption.symbol)\(amt)")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)

                    if store.activeOption == .dolar || store.activeOption == .euro || store.activeOption == .usdt {
                        DisclosureGroup("Consultar tasa de otra fecha", isExpanded: $showHistoricalPicker) {
                            DatePicker(
                                "Fecha",
                                selection: $store.historicalDate,
                                in: ...Date(),
                                displayedComponents: .date
                            )
                            .onChange(of: store.historicalDate) { _, newDate in
                                Task { await store.applyHistoricalDate(newDate) }
                            }

                            if !store.historicalStatusText.isEmpty {
                                HStack {
                                    Text(store.historicalStatusText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if store.usingHistoricalRate {
                                        Button("Usar hoy") {
                                            store.clearHistoricalRate()
                                        }
                                        .font(.caption.weight(.bold))
                                    }
                                }
                            }
                        }
                        .font(.subheadline)
                    }
                } header: {
                    Text("Conversión")
                } footer: {
                    Text("Tasa aplicada: \(store.effectiveConverterRate > 0 ? ValoFormat.bs(store.effectiveConverterRate) : "Sin conexión")")
                }

                // 3. Resultado Principal y Botones Amplios con Contraste Garantizado
                Section("Resultado") {
                    VStack(spacing: 14) {
                        VStack(spacing: 4) {
                            Text("Equivale a")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text(store.currentResultDisplay)
                                .font(.system(size: 34, weight: .heavy, design: .rounded).monospacedDigit())
                                .minimumScaleFactor(0.65)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)

                        HStack(spacing: 10) {
                            ValoSecondaryButton(title: "Copiar número", systemImage: "number") {
                                focusedField = nil
                                KeyboardHelper.dismiss()
                                store.copyConverterNumber()
                            }

                            ValoSecondaryButton(title: "Copiar detalle", systemImage: "doc.on.doc") {
                                focusedField = nil
                                KeyboardHelper.dismiss()
                                store.copyConverterDetail()
                            }
                        }

                        ValoPrimaryButton(
                            title: "Datos de Pago Móvil / Cobrar",
                            systemImage: "iphone.gen3.radiowaves.left.and.right",
                            tint: .blue
                        ) {
                            focusedField = nil
                            KeyboardHelper.dismiss()
                            store.showQuickPagoMovilSheet = true
                        }

                        if !store.divisaInput.isEmpty || !store.bsInput.isEmpty {
                            ValoSecondaryButton(
                                title: "Limpiar campos",
                                systemImage: "trash",
                                isDestructive: true
                            ) {
                                focusedField = nil
                                KeyboardHelper.dismiss()
                                store.clearConverter()
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Valo")
            .refreshable {
                await store.refreshRates()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        focusedField = nil
                        KeyboardHelper.dismiss()
                        store.showSettingsSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Ajustes")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        focusedField = nil
                        KeyboardHelper.dismiss()
                        Task { await store.refreshRates() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(store.isSyncing)

                    if let shareUrl = URL(string: "https://carlettocoding.github.io/valo-calculadora/") {
                        ShareLink(item: shareUrl, message: Text("Prueba Valo — Conversor y herramientas cambiarias para Venezuela")) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Subvistas Privadas

    private func stockRateTile(title: String, icon: String, tint: Color, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .font(.subheadline)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value > 0 ? ValoFormat.bs(value) : "Cargando...")
                .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(.primary)
                .minimumScaleFactor(0.72)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func spreadRow(label: String, official: Double, market: Double, accent: Color) -> some View {
        let diff = market - official
        let pct = (diff / official) * 100.0
        let sign = diff >= 0 ? "+" : "−"
        let badgeColor: Color = diff >= 0 ? accent : .red

        return HStack {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(sign)Bs \(ValoFormat.simple(abs(diff))) (\(diff >= 0 ? "+" : "")\(String(format: "%.2f", pct))%)")
                .font(.caption.weight(.bold).monospacedDigit())
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(badgeColor.opacity(0.14), in: Capsule())
                .foregroundStyle(badgeColor)
        }
    }

    private func rateOptionPill(_ opt: RateOption) -> some View {
        let isSelected = store.activeOption == opt
        return Button {
            focusedField = nil
            KeyboardHelper.dismiss()
            store.clearHistoricalRate()
            store.activeOption = opt
            store.recalculateConverter()
            store.triggerHaptic(.light)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: opt.sfSymbol)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .white : .blue)
                Text(opt.shortTitle)
                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? .white : .primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(
                isSelected ? Color.blue : Color(.tertiarySystemFill),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private func appendOperator(_ op: String) {
        let spaced = (op == "(" || op == ")") ? op : " \(op) "
        switch focusedField {
        case .bs:
            store.onBsEdited(store.bsInput + spaced)
        case .customRate:
            store.onCustomRateEdited(store.customRateText + spaced)
        default:
            store.onDivisaEdited(store.divisaInput + spaced)
        }
    }

    private func evaluateActiveField() {
        switch focusedField {
        case .bs:
            let val = MathEvaluator.evaluate(store.bsInput)
            if val > 0 {
                store.onBsEdited(ValoFormat.bankAmount(val))
                store.recordCurrentCalculation()
            }
        case .customRate:
            let val = MathEvaluator.evaluate(store.customRateText)
            if val > 0 {
                store.onCustomRateEdited(ValoFormat.bankAmount(val))
            }
        case .divisa:
            let val = MathEvaluator.evaluate(store.divisaInput)
            if val > 0 {
                store.onDivisaEdited(ValoFormat.bankAmount(val))
                store.recordCurrentCalculation()
            }
        case .none:
            break
        }
    }
}
