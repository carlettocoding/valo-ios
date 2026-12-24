import Foundation
import BackgroundTasks
import UserNotifications
import WidgetKit
import UIKit

enum BcvNotificationManager {
    /// Lee dinámicamente el identificador real del Info.plist firmado (100% compatible con re-firmado de SideStore / AltStore)
    static var refreshTaskIdentifier: String {
        if let permitted = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String],
           let first = permitted.first, !first.isEmpty {
            return first
        }
        let bundleId = Bundle.main.bundleIdentifier ?? "com.carlitos.valoMobile"
        return "\(bundleId).bcvrefresh"
    }

    /// Identificador del daemon de red en segundo plano (nsurlsessiond)
    static var urlSessionIdentifier: String {
        let bundleId = Bundle.main.bundleIdentifier ?? "com.carlitos.valoMobile"
        return "\(bundleId).bcvdaemon"
    }

    /// Intervalo inteligente según ventana de publicación del BCV y calendario bancario SUDEBAN (hora de Caracas)
    static func nextCheckIntervalSeconds(from now: Date = Date()) -> TimeInterval {
        // En fines de semana o feriados bancarios/nacionales (ej. 24/12, 25/12, 31/12, Lunes Bancarios), no hay mesas de cambio
        guard ValoAPIService.isVenezuelaBankingDay(now) else {
            return 3 * 60 * 60
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = ValoAPIService.caracasTimeZone
        let hour = cal.component(.hour, from: now)

        if (12..<21).contains(hour) {
            // Ventana principal en días hábiles bancarios en la que el BCV publica la próxima tasa (12:00 m a 8:59 p.m. VET)
            return 15 * 60
        } else if (7..<12).contains(hour) {
            return 25 * 60
        } else {
            return 60 * 60
        }
    }

    /// Programa ambos motores nativos de iOS: BGAppRefreshTask + URLSession Background Daemon (nsurlsessiond)
    static func scheduleNextRefresh() {
        guard SharedStorage.notificationsEnabled else {
            BcvBackgroundDaemon.shared.cancelPendingTasks()
            BGTaskScheduler.shared.cancelAllTaskRequests()
            SharedStorage.backgroundScheduleStatusText = "Desactivado por el usuario"
            return
        }

        // Asegurar que la sesión background esté inicializada con su delegado
        BcvBackgroundDaemon.shared.activateAndScheduleNext()

        let interval = nextCheckIntervalSeconds()
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: interval)
        do {
            try BGTaskScheduler.shared.submit(request)
            let mins = Int(interval / 60)
            SharedStorage.backgroundScheduleStatusText = "Activo (ciclo cada ~\(mins) min)"
        } catch {
            // Aunque BGTaskScheduler sea restringido o ya esté encolado, nsurlsessiond sigue respaldando el chequeo
            SharedStorage.backgroundScheduleStatusText = "Daemon de red activo"
        }
    }

    /// Ejecutado cuando SwiftUI despierta la escena mediante .backgroundTask(.appRefresh(...))
    static func handleSwiftUIAppRefresh() async {
        scheduleNextRefresh()
        await performBackgroundRateCheck(preloadedDolarVzlaData: nil, origin: "AppRefresh")
    }

    /// Procesa datos descargados o consulta en vivo, dispara la notificación si hay nueva tasa y actualiza Widgets
    static func performBackgroundRateCheck(preloadedDolarVzlaData: Data?, origin: String) async {
        var updatedSnapshot: RateSnapshot? = nil

        if let data = preloadedDolarVzlaData, !data.isEmpty {
            updatedSnapshot = ValoAPIService.applyDolarVzlaJSON(data)
        }

        if updatedSnapshot == nil {
            updatedSnapshot = await ValoAPIService.fetchLiveRates()
        }

        if let snap = updatedSnapshot {
            SharedStorage.lastBackgroundCheckText = "\(ValoAPIService.venezuelaTimestampString()) (\(origin))"
            await checkAndNotifyIfNewRate(snap)
            WidgetCenter.shared.reloadAllTimelines()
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

        let delivered = await postSimpleRateNotification(
            usd: snapshot.tasaNuevaUsd,
            eur: snapshot.tasaNuevaEur,
            vigencia: snapshot.tasaNuevaFechaTexto.isEmpty ? "Próximo Día" : snapshot.tasaNuevaFechaTexto,
            identifier: "bcv_new_rate_\(snapshot.tasaNuevaRawDate)",
            immediate: true
        )
        if delivered {
            SharedStorage.lastNotifiedBcvDate = snapshot.tasaNuevaRawDate
        }
    }

    static func sendTestNotification(snapshot: RateSnapshot) async -> Bool {
        let granted = await requestPermissionIfNeeded()
        guard granted else { return false }

        let usdSample = snapshot.hayTasaNueva && snapshot.tasaNuevaUsd > 0 ? snapshot.tasaNuevaUsd : (snapshot.bcvUsd > 0 ? snapshot.bcvUsd : 758.20)
        let eurSample = snapshot.hayTasaNueva && snapshot.tasaNuevaEur > 0 ? snapshot.tasaNuevaEur : (snapshot.bcvEur > 0 ? snapshot.bcvEur : 822.45)
        let activeDateStr = snapshot.hayTasaNueva && !snapshot.tasaNuevaRawDate.isEmpty
            ? snapshot.tasaNuevaRawDate
            : ValoAPIService.venezuelaDateString()
        let vigencia = snapshot.hayTasaNueva && !snapshot.tasaNuevaFechaTexto.isEmpty
            ? snapshot.tasaNuevaFechaTexto
            : ValoAPIService.formatVigenciaLabel(activeDateStr)

        return await postSimpleRateNotification(
            usd: usdSample,
            eur: eurSample,
            vigencia: vigencia,
            identifier: "bcv_test_\(Int(Date().timeIntervalSince1970))",
            immediate: false,
            isTest: true
        )
    }

    @discardableResult
    private static func postSimpleRateNotification(
        usd: Double,
        eur: Double,
        vigencia: String,
        identifier: String,
        immediate: Bool,
        isTest: Bool = false
    ) async -> Bool {
        let content = UNMutableNotificationContent()
        content.title = isTest ? "🧪 [Prueba] Nueva Tasa BCV Publicada" : "✨ Nueva Tasa BCV Publicada"
        // Formato simple solicitado por el usuario: XXX,XX (2 decimales) y día exacto de la tasa (sin etiqueta 'Mañana')
        let usdSimple = ValoFormat.simple(usd)
        if eur > 0 {
            let eurSimple = ValoFormat.simple(eur)
            content.body = "Tasa del \(vigencia): Dólar Bs. \(usdSimple) • Euro Bs. \(eurSimple)"
        } else {
            content.body = "Tasa del \(vigencia): Dólar Bs. \(usdSimple)"
        }
        content.sound = .default
        content.interruptionLevel = .active

        // En segundo plano usamos trigger: nil para entrega inmediata a través de usernoted antes de que iOS suspenda el proceso
        let trigger: UNNotificationTrigger? = immediate ? nil : UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Daemon Diferido de Red (nsurlsessiond) para Chequeo BCV sin Servidor Push (Compatible con SideStore)

final class BcvBackgroundDaemon: NSObject, URLSessionDownloadDelegate {
    static let shared = BcvBackgroundDaemon()

    private let stateLock = NSLock()
    private var latestPayload: Data?
    private var processingTask: Task<Void, Never>?
    private var wakeupContinuation: CheckedContinuation<Void, Never>?

    private lazy var backgroundSession: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: BcvNotificationManager.urlSessionIdentifier)
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.waitsForConnectivity = true
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 60 * 60 * 12
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    /// Inicializa la sesión y encola la próxima descarga diferida en nsurlsessiond si no hay una próxima vigente
    func activateAndScheduleNext(forceReplace: Bool = false) {
        guard SharedStorage.notificationsEnabled else { return }
        let session = backgroundSession

        session.getAllTasks { tasks in
            let now = Date()
            let interval = BcvNotificationManager.nextCheckIntervalSeconds(from: now)
            let targetDate = now.addingTimeInterval(interval)

            if !forceReplace {
                let hasValidPending = tasks.contains { t in
                    (t.state == .running || t.state == .suspended) &&
                    (t.earliestBeginDate == nil || t.earliestBeginDate! <= now.addingTimeInterval(interval + 15 * 60))
                }
                if hasValidPending {
                    return
                }
            }

            for t in tasks {
                t.cancel()
            }

            guard let url = URL(string: "https://rates.dolarvzla.com/bcv/current.json?bg=\(Int(targetDate.timeIntervalSince1970))") else {
                return
            }

            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")

            let downloadTask = session.downloadTask(with: req)
            downloadTask.earliestBeginDate = targetDate
            downloadTask.countOfBytesClientExpectsToSend = 200
            downloadTask.countOfBytesClientExpectsToReceive = 1024
            downloadTask.resume()
        }
    }

    func cancelPendingTasks() {
        backgroundSession.getAllTasks { tasks in
            for t in tasks { t.cancel() }
        }
    }

    /// Mantiene viva la escena SwiftUI durante .backgroundTask(.urlSession(...)) hasta procesar el JSON y emitir la alerta
    func handleWakeupEvents() async {
        _ = backgroundSession

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            stateLock.lock()
            // Si había una continuación previa colgada, liberarla primero
            let old = wakeupContinuation
            wakeupContinuation = cont
            stateLock.unlock()
            old?.resume()

            // Salvaguarda máxima de 22s para devolver siempre el control a iOS a tiempo
            Task {
                try? await Task.sleep(nanoseconds: 22_000_000_000)
                self.resumeWakeupIfNeeded()
            }
        }
    }

    private func resumeWakeupIfNeeded() {
        stateLock.lock()
        let cont = wakeupContinuation
        wakeupContinuation = nil
        stateLock.unlock()
        cont?.resume()
    }

    // MARK: - URLSessionDownloadDelegate

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // Leer los ~200 bytes inmediatamente antes de que URLSession elimine el archivo temporal
        if let data = try? Data(contentsOf: location), !data.isEmpty {
            stateLock.lock()
            latestPayload = data
            stateLock.unlock()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        // Si la tarea fue cancelada manualmente para reprogramar, no disparar ciclo
        if let urlErr = error as? URLError, urlErr.code == .cancelled {
            return
        }

        stateLock.lock()
        let data = latestPayload
        latestPayload = nil
        stateLock.unlock()

        let work = Task {
            await BcvNotificationManager.performBackgroundRateCheck(preloadedDolarVzlaData: data, origin: "Auto")
            if SharedStorage.notificationsEnabled {
                self.activateAndScheduleNext(forceReplace: true)
            }
        }

        stateLock.lock()
        processingTask = work
        stateLock.unlock()
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        stateLock.lock()
        let work = processingTask
        stateLock.unlock()

        Task {
            await work?.value
            if SharedStorage.notificationsEnabled {
                self.activateAndScheduleNext(forceReplace: false)
            }
            self.resumeWakeupIfNeeded()
        }
    }
}
