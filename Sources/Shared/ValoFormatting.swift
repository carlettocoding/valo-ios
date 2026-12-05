import Foundation

enum ValoFormat {
    private static let veLocale = Locale(identifier: "es_VE")

    /// Muestra tasas oficiales con hasta `maxDecimals` decimales reales (ej. Bs 755,1552) o montos a 2 decimales (ej. Bs 1.520,50)
    static func bs(_ value: Double, maxDecimals: Int = 4) -> String {
        guard value.isFinite && !value.isNaN else { return "Bs 0,00" }
        let f = NumberFormatter()
        f.locale = veLocale
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = max(2, maxDecimals)
        let formatted = f.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
        return "Bs \(formatted)"
    }

    /// Formato simple a 2 decimales con separador de miles local (ej. 758,20) para notificaciones, resúmenes y widgets
    static func simple(_ value: Double) -> String {
        guard value.isFinite && !value.isNaN else { return "0,00" }
        let f = NumberFormatter()
        f.locale = veLocale
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: value)) ?? "0,00"
    }

    /// Formato Bancario Venezolano Estricto: 2 decimales con coma y SIN separador de miles (ej. 162938,16)
    static func bankAmount(_ value: Double) -> String {
        guard value.isFinite && !value.isNaN else { return "0,00" }
        return String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }

    /// Formato de divisa (ej. $120,50 o 120,50 USD)
    static func currency(_ value: Double, symbol: String = "$") -> String {
        "\(symbol)\(simple(value))"
    }
}

// MARK: - Evaluador Aritmético Seguro (+, -, ×, ÷, paréntesis, comas y puntos)

enum MathEvaluator {
    static func evaluate(_ raw: String) -> Double {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        var expr = trimmed
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: " ", with: "")

        // Remover operadores finales colgantes para previsualización en vivo (ej. "100+")
        while let last = expr.last, "+-*/(".contains(last) {
            expr.removeLast()
        }
        guard !expr.isEmpty else { return 0 }

        // Normalizar separadores decimales (soporta tanto 1.520,50 como 1520,50 o 1520.50)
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
