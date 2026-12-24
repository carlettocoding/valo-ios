import WidgetKit
import SwiftUI
import Charts

// MARK: - Entrada Unificada para todos los Widgets de Valo

struct ValoWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: RateSnapshot
    let history30d: [HistoricalPoint]
    let activePm: PagoMovilAccount?

    static let sample: ValoWidgetEntry = {
        let now = Date()
        let cal = Calendar.current
        let sampleHistory: [HistoricalPoint] = (0..<15).map { idx in
            let d = cal.date(byAdding: .day, value: -(14 - idx) * 2, to: now) ?? now
            return HistoricalPoint(date: d, dateStr: "sample_\(idx)", value: 730.0 + Double(idx) * 2.1)
        }
        return ValoWidgetEntry(
            date: now,
            snapshot: RateSnapshot(
                bcvUsd: 755.1552,
                bcvEur: 820.4010,
                usdtP2p: 915.50,
                paralelo: 915.50,
                hayTasaNueva: true,
                tasaNuevaUsd: 758.20,
                tasaNuevaEur: 823.10,
                tasaNuevaFechaTexto: "Lunes 28/12",
                tasaNuevaRawDate: "2026-12-06",
                lastUpdateText: "04:30 PM"
            ),
            history30d: sampleHistory,
            activePm: PagoMovilAccount(
                id: "sample",
                bankCode: "0134",
                bankName: "Banesco",
                docType: "V",
                docNumber: "12345678",
                phonePrefix: "0412",
                phoneNumber: "1234567",
                alias: "Principal"
            )
        )
    }()
}

// MARK: - Proveedor Autónomo de Línea de Tiempo (HTTP Directo + Almacenamiento Local)

struct ValoTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ValoWidgetEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping (ValoWidgetEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
            return
        }
        let snap = SharedStorage.loadSnapshot()
        let accounts = SharedStorage.loadPagoMovilAccounts()
        let activeId = SharedStorage.activePagoMovilId
        let pm = accounts.first(where: { $0.id == activeId }) ?? accounts.first
        completion(ValoWidgetEntry(date: Date(), snapshot: snap.bcvUsd > 0 ? snap : ValoWidgetEntry.sample.snapshot, history30d: ValoWidgetEntry.sample.history30d, activePm: pm))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ValoWidgetEntry>) -> Void) {
        Task {
            let liveSnap = await ValoAPIService.fetchLiveRates()
            let historyAll = (try? await ValoAPIService.fetchHistory(source: .dolarBcv)) ?? []
            let historySlice = Array(historyAll.suffix(22))

            let accounts = SharedStorage.loadPagoMovilAccounts()
            let activeId = SharedStorage.activePagoMovilId
            let pm = accounts.first(where: { $0.id == activeId }) ?? accounts.first

            let entry = ValoWidgetEntry(
                date: Date(),
                snapshot: liveSnap.bcvUsd > 0 ? liveSnap : ValoWidgetEntry.sample.snapshot,
                history30d: historySlice.count >= 2 ? historySlice : ValoWidgetEntry.sample.history30d,
                activePm: pm
            )

            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 25, to: Date()) ?? Date().addingTimeInterval(1500)
            completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
        }
    }
}

// MARK: - WIDGET 1: Valo Cotizaciones y Monitor (Small, Medium, Large + Lock Screen)

struct ValoRatesWidgetView: View {
    var entry: ValoWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallHomeView
        case .systemMedium:
            mediumHomeView
        case .systemLarge:
            largeMonitorView
        case .accessoryRectangular:
            lockRectangularView
        case .accessoryInline:
            lockInlineView
        case .accessoryCircular:
            lockCircularView
        default:
            smallHomeView
        }
    }

    private var spreadPct: Double {
        guard entry.snapshot.bcvUsd > 0, entry.snapshot.usdtP2p > 0 else { return 0 }
        return ((entry.snapshot.usdtP2p - entry.snapshot.bcvUsd) / entry.snapshot.bcvUsd) * 100.0
    }

    // 1A. Home Screen Pequeño (2x2)
    private var smallHomeView: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label("Valo", systemImage: "dollarsign.arrow.circlepath")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.blue)
                Spacer()
            }

            Spacer(minLength: 2)

            Text("Dólar BCV")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)

            Text("Bs \(ValoFormat.simple(entry.snapshot.bcvUsd))")
                .font(.system(size: 20, weight: .heavy, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.75)
                .lineLimit(1)

            if entry.snapshot.hayTasaNueva && entry.snapshot.tasaNuevaUsd > 0 {
                Text("✨ Mañana: \(ValoFormat.simple(entry.snapshot.tasaNuevaUsd))")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            } else if entry.snapshot.usdtP2p > 0 {
                Text("USDT: \(ValoFormat.simple(entry.snapshot.usdtP2p)) (\(spreadPct >= 0 ? "+" : "")\(String(format: "%.1f", spreadPct))%)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .widgetURL(URL(string: "valo://calc"))
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // 1B. Home Screen Mediano (4x2 - Las 4 Tasas)
    private var mediumHomeView: some View {
        let prom = entry.snapshot.promedio(mode: .hoy)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Valo Cotizaciones", systemImage: "dollarsign.arrow.circlepath")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.blue)
                Spacer()
                if entry.snapshot.hayTasaNueva && entry.snapshot.tasaNuevaUsd > 0 {
                    Text("✨ Nueva: \(ValoFormat.simple(entry.snapshot.tasaNuevaUsd))")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(.orange)
                } else {
                    Text(entry.snapshot.lastUpdateText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                miniRateCell(title: "Dólar BCV", value: entry.snapshot.bcvUsd, tint: .blue)
                miniRateCell(title: "Euro BCV", value: entry.snapshot.bcvEur, tint: .indigo)
                miniRateCell(title: "Promedio", value: prom, tint: .teal)
                miniRateCell(title: "USDT P2P", value: entry.snapshot.usdtP2p, tint: .green)
            }
        }
        .widgetURL(URL(string: "valo://calc"))
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // 1C. Home Screen Grande (4x4 - 4 Tasas + Swift Charts + Tabla Rápida)
    private var largeMonitorView: some View {
        let prom = entry.snapshot.promedio(mode: .hoy)
        let bcv = entry.snapshot.bcvUsd
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Valo Monitor", systemImage: "chart.xyaxis.line")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(.blue)
                Spacer()
                if entry.snapshot.hayTasaNueva && entry.snapshot.tasaNuevaUsd > 0 {
                    Text("✨ Mañana: \(ValoFormat.simple(entry.snapshot.tasaNuevaUsd))")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.orange)
                } else {
                    Text(entry.snapshot.lastUpdateText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                miniRateCell(title: "Dólar BCV", value: bcv, tint: .blue)
                miniRateCell(title: "Euro BCV", value: entry.snapshot.bcvEur, tint: .indigo)
                miniRateCell(title: "Promedio", value: prom, tint: .teal)
                miniRateCell(title: "USDT P2P", value: entry.snapshot.usdtP2p, tint: .green)
            }

            let vals = entry.history30d.map(\.value)
            let minV = vals.min() ?? 0
            let maxV = vals.max() ?? 100
            let span = max(maxV - minV, minV * 0.008)
            let yMin = max(0, minV - span * 0.15)
            let yMax = maxV + span * 0.15

            Chart(entry.history30d) { pt in
                AreaMark(x: .value("Día", pt.date), yStart: .value("Base", yMin), yEnd: .value("Bs", pt.value))
                    .foregroundStyle(LinearGradient(colors: [.blue.opacity(0.25), .clear], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Día", pt.date), y: .value("Bs", pt.value))
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartXAxis(.hidden)
            .chartYScale(domain: yMin...yMax)
            .clipped()
            .frame(maxHeight: .infinity)

            Divider()

            HStack {
                ForEach([5, 10, 20, 50, 100], id: \.self) { amt in
                    VStack(spacing: 1) {
                        Text("$\(amt)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(ValoFormat.simple(Double(amt) * bcv))
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .widgetURL(URL(string: "valo://history"))
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // 1D. Lock Screen Rectangular
    private var lockRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("VALO • TASAS HOY")
                .font(.system(size: 9, weight: .heavy))
                .foregroundStyle(.secondary)
            Text("BCV: \(ValoFormat.simple(entry.snapshot.bcvUsd)) | ₮ \(ValoFormat.simple(entry.snapshot.usdtP2p))")
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if entry.snapshot.hayTasaNueva && entry.snapshot.tasaNuevaUsd > 0 {
                Text("✨ Mañana: \(ValoFormat.simple(entry.snapshot.tasaNuevaUsd))")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .lineLimit(1)
            } else {
                Text("Prom: \(ValoFormat.simple(entry.snapshot.promedio(mode: .hoy)))")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .widgetURL(URL(string: "valo://calc"))
        .containerBackground(.clear, for: .widget)
    }

    // 1E. Lock Screen En Línea (sobre la hora)
    private var lockInlineView: some View {
        Group {
            if entry.snapshot.hayTasaNueva && entry.snapshot.tasaNuevaUsd > 0 {
                Text("✨ BCV Mañana \(ValoFormat.simple(entry.snapshot.tasaNuevaUsd))")
            } else {
                Text("💵 BCV \(ValoFormat.simple(entry.snapshot.bcvUsd)) • 🪙 \(ValoFormat.simple(entry.snapshot.usdtP2p))")
            }
        }
        .widgetURL(URL(string: "valo://calc"))
        .containerBackground(.clear, for: .widget)
    }

    // 1F. Lock Screen Circular
    private var lockCircularView: some View {
        let clampedSpread = min(max(abs(spreadPct) / 40.0, 0.08), 1.0)
        return Gauge(value: clampedSpread) {
            Text("$")
                .font(.caption2.weight(.heavy))
        } currentValueLabel: {
            Text(String(format: "%.0f", entry.snapshot.bcvUsd))
                .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.7)
        }
        .gaugeStyle(.accessoryCircular)
        .widgetURL(URL(string: "valo://calc"))
        .containerBackground(.clear, for: .widget)
    }

    private func miniRateCell(title: String, value: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(value > 0 ? "Bs \(ValoFormat.simple(value))" : "---")
                .font(.system(size: 13, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ValoRatesWidget: Widget {
    let kind: String = "ValoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ValoTimelineProvider()) { entry in
            ValoRatesWidgetView(entry: entry)
        }
        .configurationDisplayName("Valo Cotizaciones")
        .description("Tasas en vivo del BCV, Promedio, USDT y gráfica para pantalla de inicio y bloqueo.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCircular
        ])
    }
}

// MARK: - WIDGET 2: Valo Tabla Rápida de Bolsillo ($1 a $100)

struct ValoPocketTableWidgetView: View {
    let entry: ValoWidgetEntry

    var body: some View {
        let bcv = entry.snapshot.bcvUsd
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Tabla Rápida BCV", systemImage: "tablecells.fill")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.blue)
                Spacer()
                Text("1$ = Bs \(ValoFormat.simple(bcv))")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach([1, 5, 10, 20, 50, 100], id: \.self) { usd in
                    VStack(alignment: .leading, spacing: 1) {
                        Text("$\(usd)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.blue)
                        Text("Bs \(ValoFormat.simple(Double(usd) * bcv))")
                            .font(.system(size: 11, weight: .bold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
        .widgetURL(URL(string: "valo://calc"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct ValoPocketTableWidget: Widget {
    let kind: String = "ValoPocketTableWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ValoTimelineProvider()) { entry in
            ValoPocketTableWidgetView(entry: entry)
        }
        .configurationDisplayName("Valo Tabla de Bolsillo")
        .description("Consulta al instante cuánto son $1, $5, $10, $20, $50 y $100 en Bolívares.")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - WIDGET 3: Valo Tarjeta Rápida de Pago Móvil

struct ValoPagoMovilWidgetView: View {
    let entry: ValoWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Pago Móvil", systemImage: "iphone.gen3.radiowaves.left.and.right")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.blue)
                Spacer()
                if let pm = entry.activePm {
                    Text(pm.bankCode)
                        .font(.caption2.weight(.heavy).monospaced())
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.blue.opacity(0.16), in: RoundedRectangle(cornerRadius: 4))
                        .foregroundStyle(.blue)
                }
            }

            Spacer(minLength: 2)

            if let pm = entry.activePm {
                Text(pm.bankName)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                if !pm.cleanBeneficiary.isEmpty && family == .systemMedium {
                    Text("👤 \(pm.cleanBeneficiary)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text("CI: \(pm.readableDoc)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("Tlf: \(pm.readablePhone)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
            } else {
                Text("Toca para configurar tu cuenta de Pago Móvil en Valo")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "valo://pagomovil"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct ValoPagoMovilWidget: Widget {
    let kind: String = "ValoPagoMovilWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ValoTimelineProvider()) { entry in
            ValoPagoMovilWidgetView(entry: entry)
        }
        .configurationDisplayName("Valo Mi Pago Móvil")
        .description("Muestra tu banco principal y abre tus datos para copiar o compartir con un toque.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Punto de Entrada Único de la Extensión WidgetKit

@main
struct ValoWidgetBundle: WidgetBundle {
    var body: some Widget {
        ValoRatesWidget()
        ValoPocketTableWidget()
        ValoPagoMovilWidget()
    }
}
