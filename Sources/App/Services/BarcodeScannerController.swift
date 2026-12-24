import AVFoundation
import ImageIO
import Observation
import SwiftUI
import UIKit
import Vision

// MARK: - Decodificador Nativo de Códigos de Barras en Fotos HD (Apple Vision)

enum PhotoBarcodeDecoder {
    static func detectBarcode(from imageData: Data) async -> String? {
        await Task.detached(priority: .userInitiated) {
            guard let uiImage = UIImage(data: imageData),
                  let cgImage = uiImage.cgImage else {
                return nil
            }

            let orientation = cgOrientation(from: uiImage.imageOrientation)
            let request = VNDetectBarcodesRequest()
            request.symbologies = [.ean13, .ean8, .upce, .code128]

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            do {
                try handler.perform([request])
                let results = request.results ?? []
                for obs in results {
                    if let payload = obs.payloadStringValue {
                        let digits = payload.filter(\.isNumber)
                        if digits.count >= 8 {
                            return digits
                        }
                    }
                }
            } catch {
                return nil
            }
            return nil
        }.value
    }

    private static func cgOrientation(from uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

// MARK: - Worker de Hardware AVFoundation en Cola Serial (Sin Cruces de Actor)

final class CameraHardwareWorker: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    struct DeviceCapabilitiesSnapshot: Sendable {
        let lensCount: Int
        let hasTorch: Bool
        let torchOn: Bool
        let supportsZoom: Bool
        let activeZoom: Double
        let status: String
        let running: Bool
    }

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.carlitos.valo.barcodesession")

    private var rearLenses: [AVCaptureDevice] = []
    private var currentLensIndex: Int = 0
    private var activeDevice: AVCaptureDevice?
    private var isConfigured: Bool = false

    var onStateChanged: (@Sendable (DeviceCapabilitiesSnapshot) -> Void)?
    var onRawCodeRead: (@Sendable (String) -> Void)?

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.rearLenses.isEmpty {
                self.rearLenses = Self.discoverRearLenses()
            }
            guard let initialDevice = self.rearLenses.first else {
                self.emitSnapshot(status: "Cámara no disponible en este dispositivo", running: false)
                return
            }

            if !self.isConfigured {
                self.session.beginConfiguration()
                if self.session.canSetSessionPreset(.hd1920x1080) {
                    self.session.sessionPreset = .hd1920x1080
                } else if self.session.canSetSessionPreset(.high) {
                    self.session.sessionPreset = .high
                }

                if let input = try? AVCaptureDeviceInput(device: initialDevice),
                   self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.activeDevice = initialDevice
                }

                let metadataOutput = AVCaptureMetadataOutput()
                if self.session.canAddOutput(metadataOutput) {
                    self.session.addOutput(metadataOutput)
                    metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
                    let desired: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .code128]
                    let available = metadataOutput.availableMetadataObjectTypes
                    metadataOutput.metadataObjectTypes = desired.filter { available.contains($0) }
                }

                self.session.commitConfiguration()
                self.isConfigured = true
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }

            let appliedZoom = self.configureEnhancements(on: self.activeDevice)
            self.emitSnapshot(
                status: "Apunta al código de barras...",
                running: true,
                overrideZoom: appliedZoom
            )
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let dev = self.activeDevice, dev.hasTorch, dev.torchMode == .on {
                try? dev.lockForConfiguration()
                dev.torchMode = .off
                dev.unlockForConfiguration()
            }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    func setZoom(_ factor: Double) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.activeDevice else { return }
            do {
                try device.lockForConfiguration()
                let clamped = min(
                    max(CGFloat(factor), device.minAvailableVideoZoomFactor),
                    min(device.maxAvailableVideoZoomFactor, 6.0)
                )
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
                self.emitSnapshot(status: "Apunta al código de barras...", running: self.session.isRunning, overrideZoom: factor)
            } catch {}
        }
    }

    func toggleTorch() {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.activeDevice, device.hasTorch else { return }
            do {
                try device.lockForConfiguration()
                let nextOn = (device.torchMode != .on)
                if nextOn && device.isTorchModeSupported(.on) {
                    device.torchMode = .on
                } else {
                    device.torchMode = .off
                }
                device.unlockForConfiguration()
                self.emitSnapshot(status: "Apunta al código de barras...", running: self.session.isRunning)
            } catch {}
        }
    }

    func switchLens() {
        sessionQueue.async { [weak self] in
            guard let self, self.rearLenses.count > 1 else { return }
            self.currentLensIndex = (self.currentLensIndex + 1) % self.rearLenses.count
            let chosen = self.rearLenses[self.currentLensIndex]

            self.session.beginConfiguration()
            for existing in self.session.inputs {
                self.session.removeInput(existing)
            }
            if let input = try? AVCaptureDeviceInput(device: chosen),
               self.session.canAddInput(input) {
                self.session.addInput(input)
                self.activeDevice = chosen
            }
            self.session.commitConfiguration()

            let appliedZoom = self.configureEnhancements(on: chosen)
            self.emitSnapshot(
                status: "Apunta al código de barras...",
                running: self.session.isRunning,
                overrideZoom: appliedZoom
            )
        }
    }

    func refocus() {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.activeDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)
                }
                if device.isFocusModeSupported(.autoFocus) {
                    device.focusMode = .autoFocus
                }
                if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
                device.unlockForConfiguration()
            } catch {}
            self.emitSnapshot(status: "Apunta al código de barras...", running: self.session.isRunning)
        }
    }

    private func configureEnhancements(on device: AVCaptureDevice?) -> Double {
        guard let device else { return 1.0 }
        let zoomSupported = device.maxAvailableVideoZoomFactor >= 1.5
        var targetZoom: Double = 1.0
        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isAutoFocusRangeRestrictionSupported {
                device.autoFocusRangeRestriction = .near
            }
            if zoomSupported {
                let z = min(CGFloat(1.5), device.maxAvailableVideoZoomFactor)
                device.videoZoomFactor = z
                targetZoom = 1.5
            }
            device.unlockForConfiguration()
        } catch {}
        return targetZoom
    }

    private func emitSnapshot(status: String, running: Bool, overrideZoom: Double? = nil) {
        let dev = activeDevice
        let snap = DeviceCapabilitiesSnapshot(
            lensCount: max(1, rearLenses.count),
            hasTorch: dev?.hasTorch ?? false,
            torchOn: dev?.torchMode == .on,
            supportsZoom: (dev?.maxAvailableVideoZoomFactor ?? 1.0) >= 1.5,
            activeZoom: overrideZoom ?? Double(dev?.videoZoomFactor ?? 1.0),
            status: status,
            running: running
        )
        onStateChanged?(snap)
    }

    private static func discoverRearLenses() -> [AVCaptureDevice] {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .back
        )
        if !discovery.devices.isEmpty {
            return discovery.devices
        }
        if let fallback = AVCaptureDevice.default(for: .video) {
            return [fallback]
        }
        return []
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        for obj in metadataObjects {
            if let readable = obj as? AVMetadataMachineReadableCodeObject,
               let raw = readable.stringValue {
                let cleanDigits = raw.filter(\.isNumber)
                if cleanDigits.count >= 8 {
                    onRawCodeRead?(cleanDigits)
                    break
                }
            }
        }
    }
}

// MARK: - Modelo Observable @MainActor para la Vista SwiftUI

@Observable
@MainActor
final class BarcodeCameraManager {
    private let worker = CameraHardwareWorker()

    var session: AVCaptureSession { worker.session }

    var statusText: String = "Apunta al código de barras..."
    var permissionDenied: Bool = false
    var isRunning: Bool = false
    var torchOn: Bool = false
    var hasTorch: Bool = false
    var supportsZoom: Bool = false
    var activeZoom: Double = 1.5
    var availableLensCount: Int = 1

    var onBarcodeDetected: ((String) -> Void)?

    private var lastDetectedCode: String = ""
    private var lastDetectedDate: Date = .distantPast

    init() {
        worker.onStateChanged = { [weak self] snap in
            Task { @MainActor in
                guard let self else { return }
                self.availableLensCount = snap.lensCount
                self.hasTorch = snap.hasTorch
                self.torchOn = snap.torchOn
                self.supportsZoom = snap.supportsZoom
                self.activeZoom = snap.activeZoom
                self.statusText = snap.status
                self.isRunning = snap.running
            }
        }

        worker.onRawCodeRead = { [weak self] cleanDigits in
            Task { @MainActor in
                guard let self else { return }
                let now = Date()
                if cleanDigits != self.lastDetectedCode || now.timeIntervalSince(self.lastDetectedDate) > 2.5 {
                    self.lastDetectedCode = cleanDigits
                    self.lastDetectedDate = now
                    self.statusText = "Leído: \(cleanDigits)"
                    self.onBarcodeDetected?(cleanDigits)
                }
            }
        }
    }

    func start() {
        lastDetectedCode = ""
        let auth = AVCaptureDevice.authorizationStatus(for: .video)
        switch auth {
        case .authorized:
            permissionDenied = false
            worker.startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    if granted {
                        self.permissionDenied = false
                        self.worker.startSession()
                    } else {
                        self.permissionDenied = true
                        self.statusText = "Permiso de cámara denegado en Ajustes"
                    }
                }
            }
        default:
            permissionDenied = true
            statusText = "Activa la cámara en Ajustes o usa el botón Foto"
        }
    }

    func stop() {
        isRunning = false
        torchOn = false
        worker.stopSession()
    }

    func setZoom(_ factor: Double) {
        activeZoom = factor
        worker.setZoom(factor)
    }

    func toggleTorch() {
        worker.toggleTorch()
    }

    func switchLens() {
        guard availableLensCount > 1 else { return }
        statusText = "Cambiando lente..."
        worker.switchLens()
    }

    func refocus() {
        statusText = "Re-enfocando..."
        worker.refocus()
    }
}

// MARK: - Vista UIViewRepresentable de Previsualización de Cámara a 60fps

final class CameraPreviewUIView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var videoPreviewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        videoPreviewLayer.frame = bounds
    }
}

struct BarcodeCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> CameraPreviewUIView {
        let view = CameraPreviewUIView()
        view.backgroundColor = .black
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: CameraPreviewUIView, context: Context) {
        if uiView.videoPreviewLayer.session !== session {
            uiView.videoPreviewLayer.session = session
        }
    }
}
