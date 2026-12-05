import Foundation

enum ValoFormat {
    private static let veLocale = Locale(identifier: "es_VE")

    // Formateadores estáticos pre-alocados: evitan crear objetos pesados de Foundation durante scroll a 120 Hz
    private static let formatter2Dec: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = veLocale
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static let formatter4Dec: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = veLocale
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 4
        return f
    }()

    static let shortDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = veLocale
        df.dateFormat = "dd/MM/yyyy"
        return df
    }()

    static let historyTimestampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = veLocale
        df.dateFormat = "dd/MM hh:mm a"
        return df
    }()

    /// Muestra tasas oficiales con hasta `maxDecimals` decimales reales (ej. Bs 755,1552) o montos a 2 decimales (ej. Bs 1.520,50)
    static func bs(_ value: Double, maxDecimals: Int = 4) -> String {
        guard value.isFinite && !value.isNaN else { return "Bs 0,00" }
        let formatter = (maxDecimals <= 2) ? formatter2Dec : formatter4Dec
        let formatted = formatter.string(from: NSNumber(value: value)) ?? bankAmount(value)
        return "Bs \(formatted)"
    }

    /// Formato simple a 2 decimales con separador de miles local (ej. 758,20)
    static func simple(_ value: Double) -> String {
        guard value.isFinite && !value.isNaN else { return "0,00" }
        return formatter2Dec.string(from: NSNumber(value: value)) ?? "0,00"
    }

    /// Formato Bancario Venezolano Estricto: 2 decimales con coma y SIN separador de miles (ej. 162938,16)
    static func bankAmount(_ value: Double) -> String {
        guard value.isFinite && !value.isNaN else { return "0,00" }
        return String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }

    static func currency(_ value: Double, symbol: String = "$") -> String {
        "\(symbol)\(simple(value))"
    }
}

// MARK: - Evaluador Aritmético Seguro (+, -, ×, ÷, paréntesis, comas y puntos)

enum MathEvaluator {
    static func evaluate(_ raw: String) -> Double {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        // Fast-path directo para números simples sin operadores (evita parseo completo al escribir rápido)
        if !trimmed.contains(where: { "+-−*×/÷() ".contains($0) }) {
            let normalized: String
            if trimmed.contains(".") && trimmed.contains(",") {
                normalized = trimmed.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else if trimmed.contains(",") {
                normalized = trimmed.replacingOccurrences(of: ",", with: ".")
            } else {
                normalized = trimmed
            }
            if let direct = Double(normalized), direct.isFinite {
                return direct
            }
        }

        var expr = trimmed
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: " ", with: "")

        while let last = expr.last, "+-*/(".contains(last) {
            expr.removeLast()
        }
        guard !expr.isEmpty else { return 0 }

        if expr.contains(",") {
            let partsByOps = expr.components(separatedBy: CharacterSet(charactersIn: "+-*/()"))
            let hasThousandsDots = partsByOps.contains { token in
                token.contains(".") && token.contains(",")
            }
            if hasThousandsDots {
                expr = expr.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                expr = expr.replacingOccurrences(of: ",", with: ".")
            }
        }

        var parser = ExpressionParser(expr)
        let result = parser.parseExpression()
        guard result.isFinite && !result.isNaN else { return 0 }
        return result
    }

    private struct ExpressionParser {
        private let chars: [Character]
        private var index: Int = 0

        init(_ input: String) {
            self.chars = Array(input)
        }

        private var current: Character? {
            index < chars.count ? chars[index] : nil
        }

        mutating func parseExpression() -> Double {
            var value = parseTerm()
            while let c = current, c == "+" || c == "-" {
                index += 1
                let rhs = parseTerm()
                value = (c == "+") ? (value + rhs) : (value - rhs)
            }
            return value
        }

        private mutating func parseTerm() -> Double {
            var value = parseFactor()
            while let c = current, c == "*" || c == "/" {
                index += 1
                let rhs = parseFactor()
                if c == "*" {
                    value *= rhs
                } else {
                    value = rhs == 0 ? 0 : (value / rhs)
                }
            }
            return value
        }

        private mutating func parseFactor() -> Double {
            if let c = current {
                if c == "+" {
                    index += 1
                    return parseFactor()
                }
                if c == "-" {
                    index += 1
                    return -parseFactor()
                }
                if c == "(" {
                    index += 1
                    let val = parseExpression()
                    if current == ")" {
                        index += 1
                    }
                    return val
                }
            }
            return parseNumber()
        }

        private mutating func parseNumber() -> Double {
            var numStr = ""
            var hasDot = false
            while let c = current {
                if c.isNumber {
                    numStr.append(c)
                    index += 1
                } else if c == "." && !hasDot {
                    hasDot = true
                    numStr.append(c)
                    index += 1
                } else {
                    break
                }
            }
            return Double(numStr) ?? 0
        }
    }
}
