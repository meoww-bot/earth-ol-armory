import Foundation

public enum ArmoryFormat {
    public static func currency(_ amount: Double, code: CurrencyCode = .CNY) -> String {
        let rounded = amount >= 100 ? String(format: "%.0f", amount) : String(format: "%.1f", amount)
        return "\(code.symbol)\(rounded)"
    }

    public static func cny(_ amount: Double) -> String {
        currency(amount, code: .CNY)
    }

    public static func temp(_ celsius: Double) -> String {
        "\(Int(celsius.rounded()))°C"
    }

    public static func weight(_ grams: Int?) -> String {
        guard let grams, grams > 0 else { return "—" }
        if grams >= 1000 {
            return String(format: "%.2f kg", Double(grams) / 1000.0)
        }
        return "\(grams) g"
    }

    public static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    public static func relativeDate(_ date: Date) -> String {
        let days = max(0, Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0)
        if days == 0 { return "今天" }
        if days == 1 { return "昨天" }
        if days < 30 { return "\(days)天前" }
        let months = days / 30
        if months < 12 { return "\(months)个月前" }
        return "\(months / 12)年前"
    }
}
