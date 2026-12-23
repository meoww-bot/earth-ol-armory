import Foundation

public enum HTMLEntityDecoder {
    private static let namedEntities: [String: String] = [
        "&amp;": "&",
        "&lt;": "<",
        "&gt;": ">",
        "&quot;": "\"",
        "&#39;": "'",
        "&apos;": "'",
        "&nbsp;": " ",
        "&mdash;": "—",
        "&ndash;": "–",
        "&copy;": "©",
        "&reg;": "®",
        "&trade;": "™",
        "&deg;": "°"
    ]

    public static func decode(_ input: String) -> String {
        var result = input
        for (entity, char) in namedEntities {
            result = result.replacingOccurrences(of: entity, with: char)
        }
        // 数字实体 &#123; 与 &#x1F;
        if let regex = try? NSRegularExpression(pattern: "&#(x?[0-9A-Fa-f]+);") {
            let nsString = result as NSString
            let matches = regex.matches(in: result, range: NSRange(location: 0, length: nsString.length)).reversed()
            for match in matches {
                guard match.numberOfRanges == 2 else { continue }
                let token = nsString.substring(with: match.range(at: 1))
                let codePoint: UInt32?
                if token.lowercased().hasPrefix("x") {
                    codePoint = UInt32(token.dropFirst(), radix: 16)
                } else {
                    codePoint = UInt32(token, radix: 10)
                }
                if let cp = codePoint, let scalar = UnicodeScalar(cp) {
                    result = (result as NSString).replacingCharacters(in: match.range, with: String(scalar))
                }
            }
        }
        return result
    }

    public static func stripTags(_ html: String) -> String {
        var text = html
        if let scriptRegex = try? NSRegularExpression(pattern: "<(script|style)[^>]*>[\\s\\S]*?</\\1>", options: [.caseInsensitive]) {
            text = scriptRegex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: " ")
        }
        if let tagRegex = try? NSRegularExpression(pattern: "<[^>]+>") {
            text = tagRegex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: " ")
        }
        text = decode(text)
        return text
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
