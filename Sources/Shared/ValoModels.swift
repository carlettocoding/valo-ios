import Foundation

// MARK: - Opciones de Tasa y Fuentes Históricas

enum RateOption: String, CaseIterable, Codable, Identifiable {
    case dolar = "DOLAR"
    case euro = "EURO"
    case usdt = "USDT"
    case promedio = "PROMEDIO"
    case propia = "PROPIA"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .dolar: return "Dólar"
        case .euro: return "Euro"
        case .usdt: return "USDT"
        case .promedio: return "Promedio"
        case .propia: return "Propia"
        }
    }

    var fullTitle: String {
        switch self {
        case .dolar: return "Dólar BCV"
        case .euro: return "Euro BCV"
        case .usdt: return "USDT P2P"
        case .promedio: return "Tasa Promedio (BCV + USDT)"
        case .propia: return "Tasa Personalizada"
        }
    }

    var inputLabel: String {
        switch self {
        case .dolar: return "Dólares (USD)"
        case .euro: return "Euros (EUR)"
        case .usdt: return "USDT (Binance)"
        case .promedio: return "Dólares (Promedio)"
        case .propia: return "Divisas (USD/EUR)"
        }
    }

    var symbol: String {
        switch self {
        case .euro: return "€"
        case .usdt: return "₮"
        default: return "$"
        }
    }

    var currencyCode: String {
        switch self {
        case .euro: return "EUR"
        case .usdt: return "USDT"
        default: return "USD"
        }
    }

    var sfSymbol: String {
        switch self {
        case .dolar: return "dollarsign.circle.fill"
        case .euro: return "eurosign.circle.fill"
        case .usdt: return "bitcoinsign.circle.fill"
        case .promedio: return "scalemass.fill"
        case .propia: return "pencil.circle.fill"
        }
    }
}

enum RateDayMode: String, CaseIterable, Identifiable {
    case hoy = "HOY"
    case nueva = "NUEVA"
    var id: String { rawValue }
}

enum HistorySource: String, CaseIterable, Identifiable {
    case dolarBcv = "DOLAR_BCV"
    case euroBcv = "EURO_BCV"
    case paralelo = "PARALELO"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dolarBcv: return "Dólar BCV"
        case .euroBcv: return "Euro BCV"
        case .paralelo: return "Paralelo"
        }
    }

    var endpointPath: String {
        switch self {
        case .dolarBcv: return "dolares/oficial"
        case .euroBcv: return "euros/oficial"
        case .paralelo: return "dolares/paralelo"
        }
    }
}

// MARK: - Snapshot de Cotizaciones

struct RateSnapshot: Codable, Equatable {
    var bcvUsd: Double
    var bcvEur: Double
    var usdtP2p: Double
    var paralelo: Double
    var hayTasaNueva: Bool
    var tasaNuevaUsd: Double
    var tasaNuevaEur: Double
    var tasaNuevaFechaTexto: String
    var tasaNuevaRawDate: String
    var lastUpdateText: String

    func activeUsd(mode: RateDayMode) -> Double {
        if mode == .nueva && hayTasaNueva && tasaNuevaUsd > 0 {
            return tasaNuevaUsd
        }
        return bcvUsd
    }

    func activeEur(mode: RateDayMode) -> Double {
        if mode == .nueva && hayTasaNueva && tasaNuevaEur > 0 {
            return tasaNuevaEur
        }
        return bcvEur
    }

    func promedio(mode: RateDayMode) -> Double {
        let usd = activeUsd(mode: mode)
        if usd > 0 && usdtP2p > 0 {
            return (usd + usdtP2p) / 2.0
        }
        return usd > 0 ? usd : usdtP2p
    }

    static let empty = RateSnapshot(
        bcvUsd: 0,
        bcvEur: 0,
        usdtP2p: 0,
        paralelo: 0,
        hayTasaNueva: false,
        tasaNuevaUsd: 0,
        tasaNuevaEur: 0,
        tasaNuevaFechaTexto: "",
        tasaNuevaRawDate: "",
        lastUpdateText: "Sin sincronizar"
    )
}

// MARK: - Histórico y Cálculos

struct HistoricalPoint: Identifiable, Codable, Equatable {
    var id: String { dateStr }
    let date: Date
    let dateStr: String
    let value: Double
}

struct CalcHistoryItem: Identifiable, Codable, Equatable {
    let id: String
    let dateText: String
    let option: RateOption
    let rateValue: Double
    let divisaInput: String
    let bsInput: String
    let divisaTotal: Double
    let bsTotal: Double
    let timestamp: Date
}

// MARK: - Catálogo Oficial de 27 Bancos SUDEBAN / BCV (Pago Móvil)

struct VenezuelaBank: Identifiable, Hashable {
    var id: String { code }
    let code: String
    let name: String

    var displayLabel: String {
        "\(code) - \(name)"
    }
}

enum VenezuelaBanks {
    static let all: [VenezuelaBank] = [
        VenezuelaBank(code: "0102", name: "Banco de Venezuela (BDV)"),
        VenezuelaBank(code: "0134", name: "Banesco"),
        VenezuelaBank(code: "0105", name: "Banco Mercantil"),
        VenezuelaBank(code: "0108", name: "BBVA Provincial"),
        VenezuelaBank(code: "0172", name: "Bancamiga"),
        VenezuelaBank(code: "0191", name: "Banco Nacional de Crédito (BNC)"),
        VenezuelaBank(code: "0175", name: "Banco Digital de los Trabajadores (BDT)"),
        VenezuelaBank(code: "0114", name: "Bancaribe"),
        VenezuelaBank(code: "0163", name: "Banco del Tesoro"),
        VenezuelaBank(code: "0115", name: "Banco Exterior"),
        VenezuelaBank(code: "0174", name: "Banplus"),
        VenezuelaBank(code: "0151", name: "BFC Banco Fondo Común"),
        VenezuelaBank(code: "0138", name: "Banco Plaza"),
        VenezuelaBank(code: "0104", name: "Banco Venezolano de Crédito (BVC)"),
        VenezuelaBank(code: "0137", name: "Banco Sofitasa"),
        VenezuelaBank(code: "0168", name: "Bancrecer"),
        VenezuelaBank(code: "0169", name: "R4 Banco Microfinanciero"),
        VenezuelaBank(code: "0171", name: "Banco Activo"),
        VenezuelaBank(code: "0156", name: "100% Banco"),
        VenezuelaBank(code: "0157", name: "DelSur Banco Universal"),
        VenezuelaBank(code: "0128", name: "Banco Caroní"),
        VenezuelaBank(code: "0177", name: "BANFANB"),
        VenezuelaBank(code: "0166", name: "Banco Agrícola de Venezuela (BAV)"),
        VenezuelaBank(code: "0146", name: "Bangente"),
        VenezuelaBank(code: "0178", name: "N58 Banco Digital"),
        VenezuelaBank(code: "0173", name: "Banco Internacional de Desarrollo (BID)"),
        VenezuelaBank(code: "0601", name: "Instituto Municipal de Crédito Popular (IMCP)")
    ]

    static func name(for code: String) -> String {
        all.first(where: { $0.code == code })?.name ?? "Banco"
    }
}

struct PagoMovilAccount: Identifiable, Codable, Equatable {
    var id: String
    var bankCode: String
    var bankName: String
    var docType: String     // V, E, J, P, G
    var docNumber: String   // Solo dígitos
    var phonePrefix: String // 0412, 0422, 0414, 0424, 0416, 0426
    var phoneNumber: String // 7 dígitos
    var alias: String
    var beneficiary: String? = nil

    var cleanDoc: String { "\(docType)\(docNumber.filter(\.isNumber))" }
    var readableDoc: String { "\(docType)-\(docNumber.filter(\.isNumber))" }
    var cleanPhone: String { "\(phonePrefix)\(phoneNumber.filter(\.isNumber))" }
    var readablePhone: String { "\(phonePrefix)-\(phoneNumber.filter(\.isNumber))" }
    var bankFullLabel: String { "\(bankCode) - \(bankName)" }
    var cleanBeneficiary: String {
        let noDigits = (beneficiary ?? "").filter { !$0.isNumber }
        let collapsed = noDigits.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        return String(collapsed.prefix(42))
    }

    func formattedOutputs(includeAmount: Bool, amountBs: Double) -> (readable: String, bankPlain: String) {
        var readableLines: [String] = [
            "Datos de Pago Móvil"
        ]
        if !cleanBeneficiary.isEmpty {
            readableLines.append("Beneficiario: \(cleanBeneficiary)")
        }
        readableLines.append(contentsOf: [
            "Banco: \(bankFullLabel)",
            "Cédula/RIF: \(readableDoc)",
            "Teléfono: \(readablePhone)"
        ])
        var plainLines: [String] = [
            bankCode,
            cleanDoc,
            cleanPhone
        ]

        if includeAmount && amountBs > 0 {
            let amtStr = ValoFormat.bankAmount(amountBs)
            readableLines.append("Monto: \(amtStr) Bs")
            plainLines.append(amtStr)
        }

        if !cleanBeneficiary.isEmpty {
            plainLines.append(cleanBeneficiary)
        }

        return (readableLines.joined(separator: "\n"), plainLines.joined(separator: "\n"))
    }
}

// MARK: - Lista de Compras y Presupuesto

enum ShoppingItemCurrency: String, CaseIterable, Codable, Identifiable {
    case divisa = "DIVISA"
    case bs = "BS"
    var id: String { rawValue }
    var label: String { self == .divisa ? "Divisa ($/€)" : "Bolívares (Bs)" }
}

struct ShoppingItem: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var price: Double
    var currency: ShoppingItemCurrency
    var qty: Int
    var done: Bool
}

struct ShoppingState: Codable, Equatable {
    var rateOption: RateOption = .dolar
    var customRateText: String? = nil
    var budgetText: String = ""
    var items: [ShoppingItem] = []
}
