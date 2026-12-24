import PhotosUI
import SwiftUI
import UIKit

// MARK: - Contenedor Unificado en Herramientas: Mercado Pro (Prueba) + Lista Simple (Offline)

enum ShoppingHubMode: String, CaseIterable, Identifiable {
    case pro = "PRO"
    case classic = "SIMPLE"

    var id: String { rawValue }
}

struct ShoppingHubToolView: View {
    @Bindable var store: ValoStore
    @AppStorage("valo_ios_shopping_hub_mode") private var modeRaw: String = ShoppingHubMode.pro.rawValue
    @State private var vm = MercadoProViewModel()

    private var activeMode: ShoppingHubMode {
        ShoppingHubMode(rawValue: modeRaw) ?? .pro
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Variante de Mercado", selection: $modeRaw) {
                Text("✨ Mercado Pro").tag(ShoppingHubMode.pro.rawValue)
                Text("📝 Lista Simple").tag(ShoppingHubMode.classic.rawValue)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(.systemGroupedBackground))

            if activeMode == .pro {
                MercadoProToolView(store: store, vm: vm)
                    .dynamicTypeSize(vm.state.textSize.dynamicTypeSize)
            } else {
                ShoppingListToolView(store: store)
                    .dynamicTypeSize(vm.state.textSize.dynamicTypeSize)
            }
        }
        .navigationTitle(activeMode == .pro ? "Valo Mercado Pro" : "Lista de Compras")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if activeMode == .pro && vm.isPinUnlocked {
                    Button {
                        vm.lockSession()
                        store.showToast("Mercado Pro bloqueado")
                    } label: {
                        Image(systemName: "lock.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.orange)
                    }
                    .accessibilityLabel("Bloquear acceso de desarrollo")
                }

                Button {
                    withAnimation(.snappy) {
                        vm.showTextSizePanel.toggle()
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "textformat.size")
                        Text("Aa")
                            .font(.caption.weight(.heavy))
                    }
                }
                .accessibilityLabel("Cambiar tamaño de texto")
            }
        }
    }
}

// MARK: - Vista Principal de Valo Mercado Pro (Escáner EAN, 28+ Comercios, D1 y Presupuesto)

struct MercadoProToolView: View {
    @Bindable var store: ValoStore
    @Bindable var vm: MercadoProViewModel

    @FocusState private var isFieldFocused: Bool
    @State private var cameraManager = BarcodeCameraManager()
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var laserOffsetDown: Bool = false

    private let demoProducts: [(label: String, ean: String)] = [
        ("Mavesa 445g", "0719503030123"),
        ("Mazeite 1L", "7591002000745"),
        ("Pasta Primor 1kg", "7591002000271"),
        ("Cerelac 400g", "7591016203729")
    ]

    var body: some View {
        List {
            if vm.showTextSizePanel {
                textSizeSelectorSection
            }

            if !vm.isPinUnlocked {
                developmentPinLockSection
            } else {
                liveRatesCompactSection
                storeAndRateConfigSection
                scannerAndLookupSection

                if vm.scannedResponse != nil {
                    scannedProductComparisonSection
                }

                if vm.showTextResultsCard {
                    liveTextSearchResultsSection
                }

                cartAndBudgetSection
            }
        }
        .listStyle(.insetGrouped)
        .task {
            await vm.checkInitialAuthIfNeeded()
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await handlePhotoBarcodeSelection(newItem)
            }
        }
        .onDisappear {
            if vm.showLiveScanner {
                cameraManager.stop()
                vm.showLiveScanner = false
            }
        }
    }

    // MARK: - 0a. Pared de Bloqueo por PIN de Desarrollo (Beta Privada)

    @ViewBuilder
    private var developmentPinLockSection: some View {
        Section {
            VStack(spacing: 14) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(.blue)
                    .padding(.top, 6)

                Text("BETA PRIVADA · DESARROLLO")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.15), in: Capsule())

                Text("Valo Mercado Pro")
                    .font(.title3.weight(.heavy))

                Text("Esta variante profesional conecta directamente con el motor de catálogos en vivo y memoria en la nube. Ingresa tu PIN de desarrollo para desbloquearla en este iPhone.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                SecureField("PIN de acceso", text: $vm.pinInputText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .font(.headline.monospaced())
                    .focused($isFieldFocused)

                if let err = vm.pinErrorMessage, !err.isEmpty {
                    Text("⚠️ \(err)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                ValoPrimaryButton(
                    title: vm.isVerifyingPin ? "Verificando..." : "Desbloquear Mercado Pro",
                    systemImage: "lock.open.fill",
                    isDisabled: vm.isVerifyingPin
                ) {
                    isFieldFocused = false
                    Task { await vm.submitAccessPin(store: store) }
                }
            }
            .padding(.vertical, 8)
        } footer: {
            Text("Si deseas usar una lista rápida sin conexión ni PIN, cambia arriba a la pestaña '📝 Lista Simple'.")
        }
    }

    // MARK: - 0b. Selector de Tamaño de Texto (Estilo Página Principal de Valo)

    @ViewBuilder
    private var textSizeSelectorSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Personalizar Tamaño de Texto", systemImage: "eyeglasses")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    Button("Cerrar") {
                        withAnimation(.snappy) {
                            vm.showTextSizePanel = false
                        }
                    }
                    .font(.caption.weight(.semibold))
                }

                Text("Elige el tamaño de letra más cómodo para leer precios, códigos y totales con claridad:")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(MercadoTextSizeMode.allCases) { option in
                        let isSelected = (vm.state.textSize == option)
                        Button {
                            withAnimation(.snappy) {
                                vm.setTextSize(option)
                            }
                            store.triggerHaptic(.light)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: option.icon)
                                    .font(.caption.weight(.bold))
                                Text(option.title)
                                    .font(.caption.weight(isSelected ? .heavy : .semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .padding(.horizontal, 8)
                            .foregroundStyle(isSelected ? Color.blue : Color.primary)
                            .background(
                                isSelected ? Color.blue.opacity(0.15) : Color(.tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(isSelected ? Color.blue.opacity(0.45) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - 1. Barra Compacta de Tasas en Vivo

    @ViewBuilder
    private var liveRatesCompactSection: some View {
        Section {
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        compactRateBadge(emoji: "💵", label: "BCV", value: store.activeUsdRate, tint: .primary)
                        Divider().frame(height: 14)
                        compactRateBadge(emoji: "💶", label: "EUR", value: store.activeEurRate, tint: .primary)
                        Divider().frame(height: 14)
                        compactRateBadge(emoji: "⚖️", label: "Prom", value: store.promedioRate, tint: .blue)
                        Divider().frame(height: 14)
                        compactRateBadge(emoji: "🪙", label: "USDT", value: store.snapshot.usdtP2p, tint: .green)
                    }
                }

                Button {
                    Task { await store.refreshRates(force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .rotationEffect(.degrees(store.isSyncing ? 360 : 0))
                        .frame(width: 28, height: 28)
                        .background(Color(.tertiarySystemFill), in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func compactRateBadge(emoji: String, label: String, value: Double, tint: Color) -> some View {
        HStack(spacing: 4) {
            Text(emoji)
            Text("\(label):")
                .foregroundStyle(.secondary)
            Text(value > 0 ? ValoFormat.simple(value) : "--")
                .fontWeight(.heavy)
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .font(.caption)
    }

    // MARK: - 2. Selector de Comercio Activo + Tasa del Carrito

    @ViewBuilder
    private var storeAndRateConfigSection: some View {
        Section("Comercio y Tasa de Conversión") {
            VStack(alignment: .leading, spacing: 8) {
                Text("🏪 ¿En qué supermercado o comercio estás?")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                Menu {
                    Section("🟢 Con Catálogo en Vivo") {
                        ForEach(VenezuelaMercadoCatalog.liveStores) { s in
                            storeMenuButton(s)
                        }
                    }

                    if !vm.state.customStores.isEmpty {
                        Section("⭐ Mis Comercios Guardados") {
                            ForEach(vm.state.customStores) { s in
                                storeMenuButton(s)
                            }
                        }
                    }

                    Section("🛒 Supermercados e Hipermercados") {
                        ForEach(VenezuelaMercadoCatalog.superStores) { s in
                            storeMenuButton(s)
                        }
                    }

                    Section("💊 Farmacias y Conveniencia") {
                        ForEach(VenezuelaMercadoCatalog.pharmaStores) { s in
                            storeMenuButton(s)
                        }
                    }

                    Section("🏪 Comercios Locales y Otros") {
                        ForEach(VenezuelaMercadoCatalog.localStores) { s in
                            storeMenuButton(s)
                        }
                        Button {
                            withAnimation(.snappy) {
                                vm.showCustomStoreField = true
                            }
                        } label: {
                            Label("Otro (Escribir nombre del comercio)...", systemImage: "pencil")
                        }
                    }
                } label: {
                    HStack {
                        Text(vm.showCustomStoreField ? "✍️ Otro comercio personalizado" : vm.activeStore.displayLabel)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.blue)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                if vm.showCustomStoreField {
                    HStack(spacing: 8) {
                        TextField("Ej. Abasto El Sol, Mi Supermercado...", text: $vm.customStoreInput)
                            .textFieldStyle(.roundedBorder)
                            .focused($isFieldFocused)

                        Button("Guardar") {
                            isFieldFocused = false
                            if let saved = vm.registerCustomStore(rawName: vm.customStoreInput) {
                                store.triggerSuccessHaptic()
                                store.showToast("Comercio guardado: \(saved.name)")
                            } else {
                                store.showToast("Escribe el nombre del comercio")
                            }
                        }
                        .font(.caption.weight(.heavy))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(.white)
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 8) {
                Text("💱 Tasa para convertir tu carrito")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                Picker("Tasa del carrito", selection: Binding(
                    get: { vm.state.rateOption },
                    set: { newOpt in
                        vm.state.rateOption = newOpt
                        if newOpt == .propia && (vm.state.customRateText ?? "").isEmpty && !store.customRateText.isEmpty {
                            vm.state.customRateText = store.customRateText
                        }
                        vm.persist()
                    }
                )) {
                    Text("BCV").tag(RateOption.dolar)
                    Text("EUR").tag(RateOption.euro)
                    Text("Prom").tag(RateOption.promedio)
                    Text("USDT").tag(RateOption.usdt)
                    Text("Propia").tag(RateOption.propia)
                }
                .pickerStyle(.segmented)

                if vm.state.rateOption == .propia {
                    HStack {
                        Text("Tasa personalizada (Bs)")
                            .font(.subheadline)
                        Spacer()
                        TextField("Ej. 980,00", text: Binding(
                            get: { vm.state.customRateText ?? "" },
                            set: { vm.state.customRateText = $0; vm.persist() }
                        ))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.body.weight(.bold).monospacedDigit())
                        .focused($isFieldFocused)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private func storeMenuButton(_ option: MercadoStoreOption) -> some View {
        Button {
            vm.selectStore(option.id)
        } label: {
            HStack {
                Text(option.displayLabel)
                if vm.state.activeStoreId == option.id && !vm.showCustomStoreField {
                    Image(systemName: "checkmark")
                }
            }
        }
    }

    // MARK: - 3. Escáner EAN / UPC en Vivo + Foto HD + Buscador por Texto

    @ViewBuilder
    private var scannerAndLookupSection: some View {
        Section {
            HStack(spacing: 10) {
                Button {
                    toggleLiveCameraScanner()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: vm.showLiveScanner ? "xmark.circle.fill" : "barcode.viewfinder")
                            .font(.subheadline.weight(.bold))
                        Text(vm.showLiveScanner ? "Cerrar Cámara" : "Abrir Cámara")
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .foregroundStyle(.white)
                    .background(vm.showLiveScanner ? Color.red : Color.blue, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 5) {
                        Image(systemName: UIImage(systemName: "camera.macro") != nil ? "camera.macro" : "photo")
                        Text("Foto")
                            .font(.subheadline.weight(.bold))
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 42)
                    .foregroundStyle(.primary)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 2)

            if vm.showLiveScanner {
                liveCameraScannerBox
            }

            HStack(spacing: 8) {
                TextField("Código 759... o nombre (ej. Cerelac, Harina Pan)", text: $vm.lookupText)
                    .submitLabel(.search)
                    .focused($isFieldFocused)
                    .onSubmit {
                        triggerLookup(vm.lookupText)
                    }

                Button {
                    triggerLookup(vm.lookupText)
                } label: {
                    if vm.isLoadingLookup {
                        ProgressView()
                            .frame(width: 58, height: 34)
                    } else {
                        Text("Buscar")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.blue)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                    }
                }
                .buttonStyle(.plain)
                .disabled(vm.isLoadingLookup)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("Probar:")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(demoProducts, id: \.ean) { demo in
                        Button(demo.label) {
                            isFieldFocused = false
                            vm.lookupText = demo.ean
                            triggerLookup(demo.ean)
                        }
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                isFieldFocused = false
                withAnimation(.snappy) {
                    vm.openUnlistedProductRegistration(prefillName: vm.lookupText)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle.fill")
                    Text("¿No está en la lista? Cargar producto en REF ($ / €)")
                }
                .font(.caption.weight(.heavy))
                .foregroundStyle(.orange)
            }
            .buttonStyle(.plain)
        } header: {
            HStack {
                Label("Escanear o Buscar Producto", systemImage: "barcode")
                Spacer()
                Text("PRO · Beta")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder
    private var liveCameraScannerBox: some View {
        VStack(spacing: 8) {
            ZStack {
                BarcodeCameraPreview(session: cameraManager.session)
                    .frame(height: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .onTapGesture {
                        cameraManager.refocus()
                    }

                // Marco Guía 1D + Línea Láser
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.blue.opacity(0.85), lineWidth: 2)
                    .frame(width: 245, height: 92)
                    .overlay {
                        Capsule()
                            .fill(Color.green)
                            .frame(width: 220, height: 2.5)
                            .shadow(color: .green, radius: 4)
                            .offset(y: laserOffsetDown ? 26 : -26)
                            .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true), value: laserOffsetDown)
                    }

                // Controles Superiores: Estado, Lente y Linterna
                VStack {
                    HStack(spacing: 6) {
                        Text("🔍 \(cameraManager.statusText)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.black.opacity(0.72), in: Capsule())

                        Spacer()

                        if cameraManager.availableLensCount > 1 {
                            Button {
                                cameraManager.switchLens()
                            } label: {
                                Text("🔄 Lente")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(.black.opacity(0.75), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        if cameraManager.hasTorch {
                            Button {
                                cameraManager.toggleTorch()
                            } label: {
                                Text("🔦 Luz")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(cameraManager.torchOn ? .yellow : .white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(cameraManager.torchOn ? Color.orange.opacity(0.45) : Color.black.opacity(0.75), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer()

                    // Controles Inferiores: Zoom 1x / 1.5x / 2x + Re-enfocar
                    HStack {
                        if cameraManager.supportsZoom {
                            HStack(spacing: 4) {
                                ForEach([1.0, 1.5, 2.0], id: \.self) { z in
                                    let selected = abs(cameraManager.activeZoom - z) < 0.2
                                    Button(z == 1.5 ? "1.5x" : "\(Int(z))x") {
                                        cameraManager.setZoom(z)
                                    }
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(selected ? Color.blue : Color.clear, in: Capsule())
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(3)
                            .background(.black.opacity(0.75), in: Capsule())
                        }

                        Spacer()

                        Button {
                            cameraManager.refocus()
                        } label: {
                            Text("🎯 Re-enfocar")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.cyan)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(.black.opacity(0.75), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }

            if cameraManager.permissionDenied {
                Button("Abrir Ajustes de iOS para permitir cámara") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.caption.weight(.bold))
            } else {
                Text("Mantén el código a 15–22 cm dentro del recuadro (1.5x / 2x ayuda a enfocar sin acercarte de más).")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .onAppear {
            laserOffsetDown = true
        }
    }

    // MARK: - 4. Ficha del Producto Escaneado, Comparativa Multi-Supermercado y Precio de Anaquel

    @ViewBuilder
    private var scannedProductComparisonSection: some View {
        let prod = vm.scannedResponse?.product
        let prodName = prod?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hasIdentifiedProduct = !prodName.isEmpty
        let rankedPrices = vm.sortedPrices(bcvUsd: store.activeUsdRate, bcvEur: store.activeEurRate)
        let showRefAdvisoryNote = vm.isUnlistedManualMode || !hasIdentifiedProduct || rankedPrices.isEmpty || vm.manualProdCurrency == .ves

        Section("Comparativa por Supermercado") {
            // Cabecera del producto
            HStack(alignment: .top, spacing: 12) {
                if let rawUrl = prod?.image_url, let imgUrl = URL(string: rawUrl) {
                    AsyncImage(url: imgUrl) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFit()
                                .frame(width: 54, height: 54)
                                .padding(4)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                        default:
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color(.tertiarySystemFill))
                                .frame(width: 54, height: 54)
                                .overlay(Image(systemName: "shippingbox").foregroundStyle(.secondary))
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(vm.currentScannedEan.isEmpty ? "REGISTRO MANUAL" : "EAN \(vm.currentScannedEan)")
                        .font(.caption2.monospaced())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color(.tertiarySystemFill), in: Capsule())

                    Text(
                        hasIdentifiedProduct
                            ? prodName
                            : (vm.currentScannedEan.isEmpty
                                ? "Producto nuevo o no listado en búsqueda"
                                : "Código nuevo — vincúlalo o anota su nombre abajo")
                    )
                    .font(.subheadline.weight(.heavy))

                    if let brand = prod?.brand, !brand.isEmpty {
                        Text("Marca: \(brand)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if vm.currentScannedEan.isEmpty {
                        Text("Guarda su precio referencial para tenerlo disponible en este comercio")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 2)

            // Asistente de vinculación inteligente (?hint=) para códigos nuevos en supermercados
            if !hasIdentifiedProduct && !vm.currentScannedEan.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("💡 Este código aún no está asociado en farmacias. Escribe 2 palabras del empaque (ej. Arroz Mary 900g) para buscar su precio en supermercados y dejar el código aprendido:")
                        .font(.caption)
                        .foregroundStyle(.orange)

                    HStack(spacing: 8) {
                        TextField("Ej. Arroz Mary 900g, Queso Paisa...", text: $vm.eanHintInput)
                            .textFieldStyle(.roundedBorder)
                            .focused($isFieldFocused)

                        Button {
                            isFieldFocused = false
                            Task { await vm.linkNewBarcodeWithHint(store: store) }
                        } label: {
                            if vm.isLinkingHint {
                                ProgressView()
                                    .padding(.horizontal, 10)
                            } else {
                                Text("🔎 Vincular")
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(Color.orange, in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(vm.isLinkingHint)
                    }
                }
                .padding(.vertical, 4)
            }

            // Lista ordenada del más barato al más caro
            if rankedPrices.isEmpty && !vm.currentScannedEan.isEmpty {
                Text("Sin precios previos para este código. Ingresa el precio del anaquel abajo (de preferencia en REF USD $ o EUR €) para guardarlo en la nube.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if !rankedPrices.isEmpty {
                ForEach(Array(rankedPrices.enumerated()), id: \.element.dto.id) { index, entry in
                    let isBest = (index == 0)
                    let sourceBadge = (entry.dto.source == "live_api") ? "🟢 En vivo" : "👥 Reportado"
                    let refTag = entry.dto.currency.uppercased() == "EUR"
                        ? "€\(ValoFormat.simple(entry.dto.price)) EUR"
                        : "$\(ValoFormat.simple(entry.usdBcvEquiv)) BCV"

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                Text("\(isBest ? "🏆 " : "")\(entry.dto.store_name)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(isBest ? .green : .primary)
                                Text(sourceBadge)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text("\(ValoFormat.bs(entry.bsEquiv, maxDecimals: 2)) · \(refTag)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button("+ Usar") {
                            let chosenName = vm.manualProdName.trimmingCharacters(in: .whitespacesAndNewlines)
                            let finalName = chosenName.isEmpty ? (hasIdentifiedProduct ? prodName : "EAN \(vm.currentScannedEan)") : chosenName
                            let curr = MercadoItemCurrency.fromCode(entry.dto.currency)
                            vm.addItemToCart(
                                ean: vm.currentScannedEan,
                                name: finalName,
                                storeName: entry.dto.store_name,
                                price: entry.dto.price,
                                currency: curr,
                                qty: vm.manualProdQty,
                                store: store
                            )
                        }
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }
            }

            // Formulario: Marcar precio del anaquel y guardar en Cloudflare D1
            VStack(alignment: .leading, spacing: 10) {
                Text("🏷️ Marcar precio del anaquel / Guardar en catálogo y mi lista")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.blue)

                if showRefAdvisoryNote {
                    Text("💡 Nota al guardar en el servidor: Carga de preferencia este producto con su precio en REF / Divisas (Dólares $ o Euros €). En Bolívares (Bs) el precio fluctúa mucho y se devalúa con la tasa, por lo que no se mantendrá actualizado al día.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(10)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                TextField("Nombre del producto", text: $vm.manualProdName)
                    .textFieldStyle(.roundedBorder)
                    .focused($isFieldFocused)

                HStack(spacing: 8) {
                    TextField("Precio unitario", text: $vm.manualProdPriceText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .font(.body.weight(.bold).monospacedDigit())
                        .focused($isFieldFocused)

                    Picker("Moneda", selection: $vm.manualProdCurrency) {
                        ForEach(MercadoItemCurrency.allCases) { curr in
                            Text(curr.label).tag(curr)
                        }
                    }
                    .labelsHidden()
                }

                Stepper("Cantidad: \(vm.manualProdQty)", value: $vm.manualProdQty, in: 1...99)
                    .font(.subheadline)

                ValoPrimaryButton(
                    title: vm.isSavingShelfPrice ? "Guardando..." : "+ Guardar precio en este comercio y sumar",
                    systemImage: "cart.badge.plus",
                    tint: .green,
                    isDisabled: vm.isSavingShelfPrice
                ) {
                    isFieldFocused = false
                    Task { await vm.saveShelfPriceAndAddToCart(store: store) }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - 5. Resultados de Búsqueda por Texto en Catálogos en Vivo

    @ViewBuilder
    private var liveTextSearchResultsSection: some View {
        Section {
            if vm.textSearchResults.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("No se encontró '\(vm.lookupText.trimmingCharacters(in: .whitespacesAndNewlines))' en los catálogos.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ValoSecondaryButton(
                        title: "Guardar este producto en REF ($ / €)",
                        systemImage: "plus.circle.fill",
                        iconColor: .orange
                    ) {
                        withAnimation(.snappy) {
                            vm.openUnlistedProductRegistration(prefillName: vm.lookupText)
                        }
                    }
                }
                .padding(.vertical, 4)
            } else {
                ForEach(vm.textSearchResults) { hit in
                    let bs = vm.priceToBs(hit.price, currencyCode: hit.currency, bcvUsd: store.activeUsdRate, bcvEur: store.activeEurRate)
                    let safeBcv = store.activeUsdRate > 0 ? store.activeUsdRate : 1
                    let usd = bs / safeBcv
                    let rawEan = hit.ean ?? ""
                    let cleanHitEan = rawEan.hasPrefix("MANUAL-") ? "" : rawEan.filter(\.isNumber)
                    let fxLabel = hit.currency.uppercased() == "EUR"
                        ? "€\(ValoFormat.simple(hit.price))"
                        : "$\(ValoFormat.simple(usd))"

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(hit.name)
                                .font(.subheadline.weight(.bold))
                                .lineLimit(2)
                            Text("\(hit.store_name) · \(fxLabel) (\(ValoFormat.bs(bs, maxDecimals: 2)))\(!cleanHitEan.isEmpty ? " · EAN \(cleanHitEan)" : "")")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button(!cleanHitEan.isEmpty ? "Comparar" : "+ Carrito") {
                            if !cleanHitEan.isEmpty {
                                vm.lookupText = cleanHitEan
                                triggerLookup(cleanHitEan)
                            } else {
                                let curr = MercadoItemCurrency.fromCode(hit.currency)
                                vm.addItemToCart(
                                    ean: "",
                                    name: hit.name,
                                    storeName: hit.store_name,
                                    price: hit.price,
                                    currency: curr,
                                    qty: 1,
                                    store: store
                                )
                            }
                        }
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }

                Button {
                    withAnimation(.snappy) {
                        vm.openUnlistedProductRegistration(prefillName: vm.lookupText)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus.circle.fill")
                        Text("¿No aparece el que buscas? Registrar nuevo producto en REF ($ / €)")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
                }
                .padding(.vertical, 2)
            }
        } header: {
            HStack {
                Text("Resultados en Catálogos en Vivo")
                Spacer()
                Button("Cerrar") {
                    vm.showTextResultsCard = false
                }
                .font(.caption.weight(.semibold))
                .textCase(nil)
            }
        }
    }

    // MARK: - 6. Carrito de Mercado, Presupuesto y Copiado Bancario Estricto (XXXX,XX)

    @ViewBuilder
    private var cartAndBudgetSection: some View {
        let totals = vm.cartTotals(store: store)
        let sym = vm.activeSymbol
        let rate = vm.activeRate(from: store)
        let maxBudget = MathEvaluator.evaluate(vm.state.budgetText)

        Section("Total Lista de Mercado (\(vm.state.items.count))") {
            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Total en Bolívares")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(ValoFormat.bs(totals.bs, maxDecimals: 2))
                            .font(.system(size: 27, weight: .heavy, design: .rounded).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("Equivalente")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text("\(sym)\(ValoFormat.simple(totals.fx))")
                            .font(.headline.weight(.heavy).monospacedDigit())
                            .foregroundStyle(.green)
                    }
                }

                HStack {
                    Text("🎯 Presupuesto máx. (\(sym))")
                        .font(.subheadline)
                    Spacer()
                    TextField("Ej. 60,00", text: Binding(
                        get: { vm.state.budgetText },
                        set: { vm.state.budgetText = $0; vm.persist() }
                    ))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.body.weight(.semibold).monospacedDigit())
                    .focused($isFieldFocused)
                }

                if maxBudget > 0 {
                    let progress = min(1.0, totals.fx / maxBudget)
                    let exceeded = totals.fx > maxBudget
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: progress)
                            .tint(exceeded ? .red : (progress > 0.85 ? .orange : .green))
                        Text(
                            exceeded
                                ? "⚠️ Excedido por \(sym)\(ValoFormat.simple(totals.fx - maxBudget))"
                                : "Disponible: \(sym)\(ValoFormat.simple(maxBudget - totals.fx))"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(exceeded ? .red : .secondary)
                    }
                }
            }
            .padding(.vertical, 4)

            if vm.state.items.isEmpty {
                VStack(spacing: 6) {
                    Text("🧺")
                        .font(.title2)
                    Text("Escanea un código de barras o busca un producto para armar tu mercado.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                ForEach(vm.state.items) { item in
                    let subBs = vm.itemSubtotalBs(item, store: store)
                    let subFx = rate > 0 ? (subBs / rate) : (item.price * Double(max(1, item.qty)))

                    HStack(spacing: 10) {
                        Button {
                            vm.toggleCartItem(id: item.id)
                        } label: {
                            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.done ? .green : .secondary)
                                .font(.title3)
                        }
                        .buttonStyle(.plain)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .font(.subheadline.weight(.bold))
                                .strikethrough(item.done)
                            Text("\(item.storeName) · x\(item.qty) · \(sym)\(ValoFormat.simple(subFx)) · \(ValoFormat.bs(subBs, maxDecimals: 2))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        HStack(spacing: 5) {
                            Button {
                                vm.adjustCartItemQty(id: item.id, delta: -1, store: store)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 27, height: 27)
                                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.adjustCartItemQty(id: item.id, delta: 1, store: store)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 27, height: 27)
                                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.removeCartItem(id: item.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.red)
                                    .frame(width: 27, height: 27)
                                    .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .opacity(item.done ? 0.58 : 1.0)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            vm.removeCartItem(id: item.id)
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                    }
                }

                // Acciones bancarias y de lista
                VStack(spacing: 8) {
                    ValoPrimaryButton(
                        title: "Copiar Bs para banco (\(ValoFormat.bankAmount(totals.bs)))",
                        systemImage: "doc.on.clipboard",
                        isDisabled: totals.bs <= 0
                    ) {
                        let bankFmt = ValoFormat.bankAmount(totals.bs)
                        UIPasteboard.general.string = bankFmt
                        store.triggerSuccessHaptic()
                        store.showToast("Copiado para banco: \(bankFmt)")
                    }

                    HStack(spacing: 8) {
                        ValoSecondaryButton(
                            title: "Copiar lista",
                            systemImage: "list.clipboard"
                        ) {
                            copyCartSummary(totals: totals, sym: sym)
                        }

                        ValoSecondaryButton(
                            title: "Vaciar",
                            systemImage: "trash",
                            isDestructive: true
                        ) {
                            vm.clearCart()
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - Acciones Auxiliares

    private func toggleLiveCameraScanner() {
        isFieldFocused = false
        if vm.showLiveScanner {
            cameraManager.stop()
            withAnimation(.snappy) {
                vm.showLiveScanner = false
            }
            return
        }

        cameraManager.onBarcodeDetected = { cleanCode in
            store.triggerSuccessHaptic()
            cameraManager.stop()
            withAnimation(.snappy) {
                vm.showLiveScanner = false
            }
            vm.lookupText = cleanCode
            triggerLookup(cleanCode)
        }
        withAnimation(.snappy) {
            vm.showLiveScanner = true
        }
        cameraManager.start()
    }

    private func triggerLookup(_ raw: String) {
        isFieldFocused = false
        Task {
            await vm.performScanOrLookup(rawQuery: raw, store: store)
        }
    }

    private func handlePhotoBarcodeSelection(_ item: PhotosPickerItem) async {
        defer { selectedPhotoItem = nil }
        store.showToast("Analizando foto en alta definición...")
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            store.showToast("No se pudo leer la imagen seleccionada")
            return
        }
        if let cleanCode = await PhotoBarcodeDecoder.detectBarcode(from: data) {
            store.triggerSuccessHaptic()
            vm.lookupText = cleanCode
            await vm.performScanOrLookup(rawQuery: cleanCode, store: store)
        } else {
            store.showToast("No se distinguió el código en la foto")
        }
    }

    private func copyCartSummary(totals: (fx: Double, bs: Double), sym: String) {
        guard !vm.state.items.isEmpty else { return }
        var lines: [String] = vm.state.items.map { it in
            let q = Double(max(1, it.qty))
            let amt: String = {
                switch it.currency {
                case .ves: return ValoFormat.bs(it.price * q, maxDecimals: 2)
                case .eur: return "€\(ValoFormat.simple(it.price * q))"
                case .usd: return "$\(ValoFormat.simple(it.price * q))"
                }
            }()
            return "• \(it.qty)x \(it.name) (\(it.storeName)) — \(amt)"
        }
        lines.append("")
        lines.append("Total: \(ValoFormat.bs(totals.bs, maxDecimals: 2)) (\(sym)\(ValoFormat.simple(totals.fx)))")
        UIPasteboard.general.string = lines.joined(separator: "\n")
        store.triggerSuccessHaptic()
        store.showToast("Lista copiada al portapapeles")
    }
}
