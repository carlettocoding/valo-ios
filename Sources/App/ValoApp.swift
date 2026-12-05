import SwiftUI

@main
struct ValoApp: App {
    @State private var store = ValoStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        BcvNotificationManager.registerBackgroundTask()
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(store: store)
                .preferredColorScheme(store.preferredColorScheme)
                .task {
                    await store.refreshRates()
                    if store.notificationsEnabled {
                        _ = await BcvNotificationManager.requestPermissionIfNeeded()
                        BcvNotificationManager.scheduleNextRefresh()
                    }
                }
                .onOpenURL { url in
                    store.handleDeepLink(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        Task { await store.refreshRates() }
                    case .background:
                        BcvNotificationManager.scheduleNextRefresh()
                    default:
                        break
                    }
                }
        }
    }
}

struct RootTabView: View {
    @Bindable var store: ValoStore

    var body: some View {
        ZStack(alignment: .top) {
            // TabView inferior estándar sin overrides opacos: activa Apple Liquid Glass en iOS 26+
            TabView(selection: $store.selectedTab) {
                CalculatorTabView(store: store)
                    .tabItem {
                        Label("Calculadora", systemImage: "dollarsign.arrow.circlepath")
                    }
                    .tag(MainTab.calculator)

                ToolsTabView(store: store)
                    .tabItem {
                        Label("Herramientas", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(MainTab.tools)

                HistoryTabView(store: store)
                    .tabItem {
                        Label("Historial", systemImage: "chart.xyaxis.line")
                    }
                    .tag(MainTab.history)
            }

            if let toast = store.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(100)
            }
        }
        .sheet(isPresented: $store.showQuickPagoMovilSheet) {
            QuickPagoMovilSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showSettingsSheet) {
            SettingsSheetView(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

// MARK: - Componentes Visuales Reutilizables Estilo Apple

struct CompactRatesHeaderRow: View {
    let store: ValoStore

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                rateChip(label: "BCV", value: store.activeUsdRate, tint: .blue)
                Divider().frame(height: 12)
                rateChip(label: "EUR", value: store.activeEurRate, tint: .indigo)
                Divider().frame(height: 12)
                rateChip(label: "Prom", value: store.promedioRate, tint: .teal)
                Divider().frame(height: 12)
                rateChip(label: "USDT", value: store.snapshot.usdtP2p, tint: .green)

                if store.dayMode == .nueva && store.snapshot.hayTasaNueva {
                    Text("✨ Nueva")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.16), in: Capsule())
                        .foregroundStyle(.orange)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func rateChip(label: String, value: Double, tint: Color) -> some View {
        HStack(spacing: 4) {
            Text("\(label):")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value > 0 ? ValoFormat.simple(value) : "--")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
        }
    }
}

struct SettingsIconBox: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

// MARK: - Hoja Nativa de Ajustes, Notificaciones BCV y Acerca de

struct SettingsSheetView: View {
    @Bindable var store: ValoStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Apariencia", selection: $store.appearanceOverrideRaw) {
                        Text("Automática (iOS)").tag("system")
                        Text("Modo Claro").tag("light")
                        Text("Modo Oscuro").tag("dark")
                    }
                } header: {
                    Text("Pantalla")
                }

                Section {
                    Toggle(isOn: $store.notificationsEnabled) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Avisar nueva tasa del BCV")
                                Text("Notificación en formato simple (Bs. XXX,XX)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            SettingsIconBox(systemName: "bell.badge.fill", color: .red)
                        }
                    }

                    Button {
                        Task {
                            let sent = await BcvNotificationManager.sendTestNotification(snapshot: store.snapshot)
                            if sent {
                                store.showToast("Notificación enviada (minimiza o mira arriba)")
                            } else {
                                store.showToast("Activa los permisos en Ajustes de iOS")
                            }
                        }
                    } label: {
                        Label("Probar notificación de Tasa Nueva", systemImage: "paperplane.fill")
                    }
                } header: {
                    Text("Actualización en Segundo Plano")
                } footer: {
                    Text("iOS consulta periódicamente en segundo plano las publicaciones vespertinas del BCV y te envía un aviso cuando cambia la tasa del siguiente día hábil.")
                }

                Section("Acerca de Valo") {
                    LabeledContent("Versión", value: "v1.9.1 (SwiftUI Nativo)")
                    LabeledContent("Desarrollado por", value: "Carlitos :p")
                    if let url = URL(string: "https://github.com/carlettocoding/valo-ios") {
                        Link(destination: url) {
                            Label("Repositorio en GitHub", systemImage: "link")
                        }
                    }
                }

                Section {
                    Text("Cálculo estrictamente referencial. Verifica siempre las tasas oficiales en los portales autorizados antes de realizar operaciones bancarias.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}
