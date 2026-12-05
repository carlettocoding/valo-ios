import SwiftUI
import UserNotifications
import UIKit

// MARK: - Delegado de Aplicación para Mostrar Banners de Notificación Incluso con la App Abierta

final class ValoAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        BcvNotificationManager.registerBackgroundTask()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}

// MARK: - Helpers Globales para Ocultar el Teclado

enum KeyboardHelper {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

@main
struct ValoApp: App {
    @UIApplicationDelegateAdaptor(ValoAppDelegate.self) private var appDelegate
    @State private var store = ValoStore()
    @Environment(\.scenePhase) private var scenePhase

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
            .onChange(of: store.selectedTab) { _, _ in
                KeyboardHelper.dismiss()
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

// MARK: - Botones e Iconos Uniformes Nativos (Inmunes al Tintado de List)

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
                (isDisabled ? Color.gray.opacity(0.45) : tint).gradient,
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
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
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
                Section("Pantalla") {
                    Picker("Apariencia", selection: $store.appearanceOverrideRaw) {
                        Text("Automática (iOS)").tag("system")
                        Text("Modo Claro").tag("light")
                        Text("Modo Oscuro").tag("dark")
                    }
                    .pickerStyle(.segmented)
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
                    Text("iOS consulta periódicamente las publicaciones del BCV y muestra una alerta cuando se emite la tasa del siguiente día hábil.")
                }

                Section("Acerca de Valo") {
                    LabeledContent("Versión", value: "v1.9.0 (Alpha SwiftUI)")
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
        }
    }
}
