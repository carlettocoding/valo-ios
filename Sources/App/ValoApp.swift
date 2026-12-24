import SwiftUI
import UserNotifications
import UIKit

// MARK: - Manejador Ligero de Notificaciones en Primer Plano (Sin UIApplicationDelegate para no interferir con WindowScene / AssistiveTouch)

final class ForegroundNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}

@main
struct ValoApp: App {
    @State private var store = ValoStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UNUserNotificationCenter.current().delegate = ForegroundNotificationDelegate.shared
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
                        Task { await store.refreshRates(force: false) }
                        if store.notificationsEnabled {
                            BcvNotificationManager.scheduleNextRefresh()
                        }
                    case .inactive, .background:
                        BcvNotificationManager.scheduleNextRefresh()
                    default:
                        break
                    }
                }
        }
        .backgroundTask(.appRefresh(BcvNotificationManager.refreshTaskIdentifier)) {
            await BcvNotificationManager.handleSwiftUIAppRefresh()
        }
        .backgroundTask(.urlSession(BcvNotificationManager.urlSessionIdentifier)) {
            await BcvBackgroundDaemon.shared.handleWakeupEvents()
        }
    }
}

struct RootTabView: View {
    @Bindable var store: ValoStore
    @AppStorage("valo_ios_global_text_size") private var globalTextSizeRaw: String = MercadoTextSizeMode.normal.rawValue

    private var activeDynamicTypeSize: DynamicTypeSize {
        (MercadoTextSizeMode(rawValue: globalTextSizeRaw) ?? .normal).dynamicTypeSize
    }

    var body: some View {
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
        .dynamicTypeSize(activeDynamicTypeSize)
        .overlay(alignment: .top) {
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
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $store.showQuickPagoMovilSheet) {
            QuickPagoMovilSheet(store: store)
                .preferredColorScheme(store.preferredColorScheme)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showSettingsSheet) {
            SettingsSheetView(store: store)
                .preferredColorScheme(store.preferredColorScheme)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

// MARK: - Botones e Iconos Uniformes Nativos

struct ValoPrimaryButton: View {
    let title: String
    let systemImage: String
    var tint: Color = .blue
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .padding(.horizontal, 12)
            .background(
                isDisabled ? Color.gray.opacity(0.45) : tint,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

struct ValoSecondaryButton: View {
    let title: String
    let systemImage: String
    var iconColor: Color = .blue
    var isDestructive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isDestructive ? .red : iconColor)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isDestructive ? .red : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 10)
            .background(
                isDestructive ? Color.red.opacity(0.10) : Color(.tertiarySystemFill),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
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
            .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

struct SettingsSheetView: View {
    @Bindable var store: ValoStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("valo_ios_global_text_size") private var globalTextSizeRaw: String = MercadoTextSizeMode.normal.rawValue
    @State private var bgStatusText: String = SharedStorage.backgroundScheduleStatusText
    @State private var lastBgCheckText: String = SharedStorage.lastBackgroundCheckText

    private var systemBgAvailable: Bool {
        UIApplication.shared.backgroundRefreshStatus == .available
    }

    private var isLowPower: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Pantalla y Tamaño de Texto") {
                    Picker("Apariencia", selection: $store.appearanceOverrideRaw) {
                        Text("Automática (iOS)").tag("system")
                        Text("Modo Claro").tag("light")
                        Text("Modo Oscuro").tag("dark")
                    }
                    .pickerStyle(.segmented)

                    Picker("Tamaño de Texto", selection: $globalTextSizeRaw) {
                        ForEach(MercadoTextSizeMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                }

                Section {
                    Toggle(isOn: $store.notificationsEnabled) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Avisar nueva tasa del BCV")
                                Text("Notificación simple (Bs. XXX,XX)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            SettingsIconBox(systemName: "bell.badge.fill", color: .red)
                        }
                    }
                    .onChange(of: store.notificationsEnabled) { _, _ in
                        BcvNotificationManager.scheduleNextRefresh()
                        bgStatusText = SharedStorage.backgroundScheduleStatusText
                    }

                    if store.notificationsEnabled {
                        LabeledContent("Motor en 2.º plano") {
                            Text(systemBgAvailable ? bgStatusText : "Pausado por iOS")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(systemBgAvailable ? .green : .orange)
                        }

                        LabeledContent("Último chequeo auto") {
                            Text(lastBgCheckText)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        if !systemBgAvailable || isLowPower {
                            VStack(alignment: .leading, spacing: 8) {
                                Label(
                                    isLowPower
                                        ? "El Modo Ahorro de Batería reduce las consultas en segundo plano de iOS."
                                        : "'Actualizar en 2.º plano' está desactivado en Ajustes de iOS.",
                                    systemImage: "exclamationmark.triangle.fill"
                                )
                                .font(.caption)
                                .foregroundStyle(.orange)

                                Button("Abrir Ajustes de iOS") {
                                    if let url = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(url)
                                    }
                                }
                                .font(.caption.weight(.bold))
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    ValoPrimaryButton(
                        title: "Probar notificación ahora",
                        systemImage: "bell.and.waves.left.and.right.fill",
                        tint: .blue
                    ) {
                        Task {
                            let sent = await BcvNotificationManager.sendTestNotification(snapshot: store.snapshot)
                            if !sent {
                                store.showToast("Activa los permisos de notificación en Ajustes de iOS")
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Notificaciones del BCV")
                } footer: {
                    Text("Valo programa chequeos automáticos cada ~15 min en horario de publicación del BCV. Importante en iOS: deja la app minimizada normalmente (si la cierras deslizándola hacia arriba en el selector de apps, iOS pausa las tareas en segundo plano hasta que vuelvas a abrirla).")
                }

                Section("Acerca de Valo iOS") {
                    let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.10.2"
                    let appBuild = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "10"
                    LabeledContent("Versión", value: "v\(appVersion) (Build \(appBuild) • SwiftUI)")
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
            .listStyle(.insetGrouped)
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                BcvNotificationManager.scheduleNextRefresh()
                bgStatusText = SharedStorage.backgroundScheduleStatusText
                lastBgCheckText = SharedStorage.lastBackgroundCheckText
            }
        }
    }
}
