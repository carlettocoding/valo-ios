import Foundation
import BackgroundTasks
import UserNotifications
import WidgetKit

enum BcvNotificationManager {
    static let taskIdentifier = "com.carlitos.valoMobile.bcvrefresh"

    static func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleAppRefresh(task: refreshTask)
        }
    }

    static func scheduleNextRefresh() {
        guard SharedStorage.notificationsEnabled else { return }
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        // Solicitar chequeo periódico (~30 min como ventana mínima sugerida a iOS)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // En simulador o si ya está encolada no interrumpe ejecución
        }
    }

    static func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    static func checkAndNotifyIfNewRate(_ snapshot: RateSnapshot) async {
        guard SharedStorage.notificationsEnabled,
              snapshot.hayTasaNueva,
              snapshot.tasaNuevaUsd > 0,
              !snapshot.tasaNuevaRawDate.isEmpty,
              snapshot.tasaNuevaRawDate != SharedStorage.lastNotifiedBcvDate else {
            return
        }

        let granted = await requestPermissionIfNeeded()
        guard granted else { return }

        await postSimpleRateNotification(
            usd: snapshot.tasaNuevaUsd,
            eur: snapshot.tasaNuevaEur,
            vigencia: snapshot.tasaNuevaFechaTexto.isEmpty ? "Próximo Día" : snapshot.tasaNuevaFechaTexto,
            identifier: "bcv_new_rate_\(snapshot.tasaNuevaRawDate)"
        )
        SharedStorage.lastNotifiedBcvDate = snapshot.tasaNuevaRawDate
    }

    static func sendTestNotification(snapshot: RateSnapshot) async -> Bool {
        let granted = await requestPermissionIfNeeded()
        guard granted else { return false }

        let usdSample = snapshot.hayTasaNueva && snapshot.tasaNuevaUsd > 0 ? snapshot.tasaNuevaUsd : (snapshot.bcvUsd > 0 ? snapshot.bcvUsd : 758.20)
        let eurSample = snapshot.hayTasaNueva && snapshot.tasaNuevaEur > 0 ? snapshot.tasaNuevaEur : (snapshot.bcvEur > 0 ? snapshot.bcvEur : 822.45)
        let vigencia = snapshot.hayTasaNueva && !snapshot.tasaNuevaFechaTexto.isEmpty ? snapshot.tasaNuevaFechaTexto : "Mañana (Prueba)"

        await postSimpleRateNotification(
            usd: usdSample,
            eur: eurSample,
            vigencia: vigencia,
            identifier: "bcv_test_\(Int(Date().timeIntervalSince1970))"
        )
        return true
    }

    private static func postSimpleRateNotification(usd: Double, eur: Double, vigencia: String, identifier: String) async {
        let content = UNMutableNotificationContent()
        content.title = "✨ Nueva Tasa BCV Publicada"
        // Formato simple solicitado por el usuario: XXX,XX (2 decimales)
        let usdSimple = ValoFormat.simple(usd)
        if eur > 0 {
            let eurSimple = ValoFormat.simple(eur)
            content.body = "\(vigencia): Dólar Bs. \(usdSimple) • Euro Bs. \(eurSimple)"
        } else {
            content.body = "\(vigencia): Dólar Bs. \(usdSimple)"
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    private static func handleAppRefresh(task: BGAppRefreshTask) {
        scheduleNextRefresh()

        let fetchTask = Task {
            let updated = await ValoAPIService.fetchLiveRates()
            await checkAndNotifyIfNewRate(updated)
            WidgetCenter.shared.reloadAllTimelines()
            task.setTaskCompleted(success: true)
        }

        task.expirationHandler = {
            fetchTask.cancel()
            task.setTaskCompleted(success: false)
        }
    }
}
