import Foundation

/// 官网链接解析结果（包含抓取到的原始元数据与智能推断后的 RPG 属性）
public struct ParsedProductDraft: Codable, Equatable, Sendable {
    public var sourceURL: String
    public var title: String
    public var brand: String
    public var modelCode: String
    public var descriptionText: String
    public var price: Double?
    public var currency: CurrencyCode
    public var imageURL: String?
    public var colorText: String?
    public var extractionSource: String   // 如 "JSON-LD 结构化数据" / "OpenGraph 元标签" / "URL 关键词推断"
    public var warnings: [String]
    public var suggestedItem: GearItem
}

public enum ProductURLParserError: LocalizedError, Sendable {
    case invalidURL
    case blockedOrForbidden(statusCode: Int, host: String)
    case networkFailure(String)
    case emptyOrScriptOnly(host: String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "请输入有效的 http/https 官网商品链接。"
        case .blockedOrForbidden(let code, let host):
            return "\(host) 拒绝了自动抓取（HTTP \(code)），常见于防爬虫验证页面。请直接在浏览器打开页面后粘贴商品标题/参数文本，或改用手动/搜索录入。"
        case .networkFailure(let message):
            return "网络请求失败：\(message)"
        case .emptyOrScriptOnly(let host):
            return "\(host) 返回的是纯前端动态渲染页面，未包含可读的商品信息。可复制网页标题与规格文本粘贴至下方进行智能解析。"
        }
    }
}

/// 官网商品链接解析器（支持 Arc'teryx / Patagonia / Shopify / JSON-LD / OpenGraph / 常规电商页面）
public enum ProductURLParser {
    /// 从远程 URL 拉取 HTML 并解析为可编辑的装备草稿
    public static func fetchAndParse(urlString: String, session: URLSession = .shared) async throws -> ParsedProductDraft {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host else {
            throw ProductURLParserError.invalidURL
        }

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ProductURLParserError.networkFailure(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw ProductURLParserError.blockedOrForbidden(statusCode: http.statusCode, host: host)
        }

        let html = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? ""

        // 遇到人机验证/反爬盾直接礼貌中止，不尝试绕过
        let lowerHTML = html.lowercased()
        if lowerHTML.contains("cf-challenge") || lowerHTML.contains("g-recaptcha") || lowerHTML.contains("just a moment...") || lowerHTML.contains("verify you are human") {
            throw ProductURLParserError.blockedOrForbidden(statusCode: 403, host: host)
        }

        let draft = parse(html: html, url: url)
        if draft.title.isEmpty {
            throw ProductURLParserError.emptyOrScriptOnly(host: host)
        }
        return draft
    }

    /// 纯本地解析 HTML（便于单元测试与用户手动粘贴 HTML/文本）
    public static func parse(html: String, url: URL) -> ParsedProductDraft {
        var title = ""
        var brand = ""
        var modelCode = ""
        var desc = ""
        var price: Double?
        var currency: CurrencyCode = guessCurrency(from: url)
        var imageURL: String?
        var colorText: String?
        var selectedOfficialColor: GearColor?
        var officialColors: [GearColor] = []
        var parsedWeightGrams: Int?
        var sourceLabel = "网页元数据"
        var warnings: [String] = []

        // 0. 优先解析 Next.js __NEXT_DATA__（始祖鸟等现代官网包含全量官方配色、色值、配色专属图与克重）
        if let nextData = extractNextDataProduct(from: html, url: url) {
            sourceLabel = "官网结构化数据 (__NEXT_DATA__)"
            if let n = nextData.name, !n.isEmpty { title = n }
            if let sku = nextData.sku, !sku.isEmpty { modelCode = sku }
            if let d = nextData.description, !d.isEmpty { desc = d }
            if let p = nextData.price { price = p }
            if let c = nextData.currency { currency = c }
            if let img = nextData.imageURL, !img.isEmpty { imageURL = img }
            if let w = nextData.weightGrams { parsedWeightGrams = w }
            if !nextData.officialColors.isEmpty {
                officialColors = nextData.officialColors
            }
            if let sel = nextData.selectedColor {
                selectedOfficialColor = sel
                colorText = sel.name
            }
        }

        // 1. 尝试 JSON-LD schema.org/Product 补缺
        if let jsonLD = extractProductJSONLD(from: html) {
            if sourceLabel == "网页元数据" { sourceLabel = "JSON-LD 结构化数据" }
            if title.isEmpty { title = jsonLD.name ?? "" }
            if brand.isEmpty { brand = jsonLD.brand ?? "" }
            if modelCode.isEmpty { modelCode = jsonLD.sku ?? "" }
            if desc.isEmpty { desc = jsonLD.description ?? "" }
            if price == nil { price = jsonLD.price }
            if let cur = jsonLD.currency, sourceLabel == "JSON-LD 结构化数据" { currency = cur }
            if imageURL == nil { imageURL = jsonLD.imageURL }
            if colorText == nil { colorText = jsonLD.color }
        }

        // 2. 用 OpenGraph / Twitter meta 补缺
        let metas = extractMetaTags(from: html)
        if title.isEmpty {
            title = metas["og:title"] ?? metas["twitter:title"] ?? extractTitleTag(from: html) ?? ""
            if !title.isEmpty && sourceLabel == "网页元数据" {
                sourceLabel = "OpenGraph 元标签"
            }
        }
        if desc.isEmpty {
            desc = metas["og:description"] ?? metas["description"] ?? metas["twitter:description"] ?? ""
        }
        if imageURL == nil {
            imageURL = metas["og:image"] ?? metas["twitter:image"]
        }
        if price == nil, let rawPrice = metas["product:price:amount"] ?? metas["og:price:amount"] {
            price = parsePrice(rawPrice)
        }
        if let rawCur = metas["product:price:currency"] ?? metas["og:price:currency"] {
            currency = CurrencyCode(rawValue: rawCur.uppercased()) ?? currency
        }
        if brand.isEmpty {
            brand = metas["product:brand"] ?? metas["og:site_name"] ?? guessBrand(from: url)
        }

        // 3. 若品牌仍为空则按域名推断
        if brand.isEmpty {
            brand = guessBrand(from: url)
        }

        // 4. 若标题仍为空但 URL slug 可读，做友好提取
        if title.isEmpty {
            title = extractTitleFromURLPath(url)
            if !title.isEmpty {
                sourceLabel = "URL 路径推断"
                warnings.append("未能读取网页正文，已根据链接路径生成草稿，建议核对属性。")
            }
        }

        // 5. 若是 HTML 且未拿到价格，正则兜底抓取 ¥/$ 价格
        if price == nil {
            price = fallbackExtractPrice(from: html, defaultCurrency: &currency)
        }

        // 清洗标题后缀（例如 "Beta LT Jacket | Arc'teryx"）
        title = cleanTitle(HTMLEntityDecoder.decode(title), brand: brand)
        desc = HTMLEntityDecoder.stripTags(desc)
        if desc.count > 260 {
            desc = String(desc.prefix(260)) + "..."
        }
        if let img = imageURL, img.hasPrefix("//") {
            imageURL = "https:\(img)"
        }

        // 6. 先检查是否命中本地装备百科（能直接获得精准克重、温区、词条）
        let combinedText = [brand, title, modelCode, colorText ?? "", desc, url.path].joined(separator: " ")
        let catalogHit = matchCatalogEntry(title: title, brand: brand, urlPath: url.path)

        let suggested: GearItem
        if let hit = catalogHit {
            let color = selectedOfficialColor
                ?? colorText.flatMap { GearColor.matchFromText($0) }
                ?? GearColor.matchFromText(combinedText)
                ?? hit.defaultColors.first
                ?? GearColor(name: "曜石黑", hex: "#1C1E22")
            var item = hit.toGearItem(color: color, purchasePrice: price ?? hit.retailPriceCNY)
            item.currency = price != nil ? currency : .CNY
            item.sourceURL = url.absoluteString
            if let img = imageURL ?? color.imageURL { item.remoteImageURL = img }
            if !officialColors.isEmpty {
                // 保留官网最新配色在前，同时合并本地百科里官网已下架的历史经典色
                let liveNames = Set(officialColors.map { $0.name.lowercased() })
                let historicExtras = hit.defaultColors.filter { c in
                    let lower = c.name.lowercased()
                    return !liveNames.contains(where: { lower.contains($0) || $0.contains(lower) })
                }
                item.officialColors = officialColors + historicExtras
            }
            if let w = parsedWeightGrams { item.weightGrams = w }
            if !modelCode.isEmpty { item.modelCode = modelCode }
            if !desc.isEmpty { item.notes = desc }
            suggested = item
            sourceLabel += " + 装备百科匹配"
        } else {
            let approxCNY = price.map { $0 * currency.approxRateToCNY }
            let inferred = AttributeInferrer.infer(from: combinedText, priceCNY: approxCNY)
            let color = selectedOfficialColor
                ?? colorText.flatMap { GearColor.matchFromText($0) }
                ?? inferred.inferredColor
                ?? GearColor(name: "曜石黑", hex: "#1C1E22")
            suggested = GearItem(
                name: title.isEmpty ? "未命名装备" : title,
                brand: brand,
                modelCode: modelCode,
                slot: inferred.slot,
                rarity: inferred.rarity,
                primaryColor: color,
                officialColors: officialColors.isEmpty ? nil : officialColors,
                remoteImageURL: imageURL ?? color.imageURL,
                stats: inferred.stats,
                tempRange: inferred.tempRange,
                material: inferred.material,
                fabricDetail: extractFabricHint(from: combinedText),
                weightGrams: parsedWeightGrams,
                perks: inferred.perks,
                styles: inferred.styles,
                scenes: inferred.scenes,
                seasons: inferred.seasons,
                purchasePrice: price ?? 0,
                retailPrice: price,
                currency: currency,
                sourceURL: url.absoluteString,
                notes: desc
            )
            if price == nil {
                warnings.append("未识别到商品价格，请在入库前手动填写实付价。")
            }
        }

        return ParsedProductDraft(
            sourceURL: url.absoluteString,
            title: suggested.name,
            brand: suggested.brand,
            modelCode: suggested.modelCode,
            descriptionText: desc,
            price: price,
            currency: currency,
            imageURL: imageURL,
            colorText: colorText,
            extractionSource: sourceLabel,
            warnings: warnings,
            suggestedItem: suggested
        )
    }

    /// 针对用户直接粘贴的纯文本商品标题/详情（官网被防爬拦住时的降级通道）
    public static func parsePastedText(_ text: String, sourceURL: String? = nil) -> ParsedProductDraft {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = cleaned.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let title = lines.first ?? "未命名装备"
        var currency: CurrencyCode = .CNY
        let price = fallbackExtractPrice(from: cleaned, defaultCurrency: &currency)
        let inferred = AttributeInferrer.infer(from: cleaned, priceCNY: price.map { $0 * currency.approxRateToCNY })
        let catalogHit = matchCatalogEntry(title: cleaned, brand: "", urlPath: sourceURL ?? "")

        var item: GearItem
        if let hit = catalogHit {
            item = hit.toGearItem(color: inferred.inferredColor ?? hit.defaultColors.first, purchasePrice: price ?? hit.retailPriceCNY)
            item.currency = price != nil ? currency : .CNY
            item.sourceURL = sourceURL
            item.notes = cleaned
        } else {
            item = GearItem(
                name: String(title.prefix(60)),
                brand: guessBrand(fromText: cleaned),
                slot: inferred.slot,
                rarity: inferred.rarity,
                primaryColor: inferred.inferredColor ?? GearColor(name: "曜石黑", hex: "#1C1E22"),
                stats: inferred.stats,
                tempRange: inferred.tempRange,
                material: inferred.material,
                fabricDetail: extractFabricHint(from: cleaned),
                perks: inferred.perks,
                styles: inferred.styles,
                scenes: inferred.scenes,
                seasons: inferred.seasons,
                purchasePrice: price ?? 0,
                currency: currency,
                sourceURL: sourceURL,
                notes: cleaned
            )
        }

        return ParsedProductDraft(
            sourceURL: sourceURL ?? "",
            title: item.name,
            brand: item.brand,
            modelCode: item.modelCode,
            descriptionText: cleaned,
            price: price,
            currency: currency,
            imageURL: nil,
            colorText: item.primaryColor.name,
            extractionSource: catalogHit != nil ? "粘贴文本 + 装备百科匹配" : "粘贴文本智能推断",
            warnings: price == nil ? ["未检测到价格，请入库前补充实付价格。"] : [],
            suggestedItem: item
        )
    }

    // MARK: - Next.js __NEXT_DATA__ 解析（始祖鸟等现代官网全量配色与图片）

    private struct NextDataProduct {
        var name: String?
        var sku: String?
        var description: String?
        var price: Double?
        var currency: CurrencyCode?
        var imageURL: String?
        var weightGrams: Int?
        var selectedColor: GearColor?
        var officialColors: [GearColor] = []
    }

    private static func extractNextDataProduct(from html: String, url: URL) -> NextDataProduct? {
        guard let regex = try? NSRegularExpression(
            pattern: "<script[^>]*id=[\"']__NEXT_DATA__[\"'][^>]*>([\\s\\S]*?)</script>",
            options: [.caseInsensitive]
        ) else { return nil }

        let ns = html as NSString
        guard let match = regex.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges >= 2 else { return nil }

        let rawJSON = ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = rawJSON.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let props = root["props"] as? [String: Any],
              let pageProps = props["pageProps"] as? [String: Any] else { return nil }

        let productDict: [String: Any]?
        if let dict = pageProps["product"] as? [String: Any] {
            productDict = dict
        } else if let str = pageProps["product"] as? String,
                  let pData = str.data(using: .utf8),
                  let dict = try? JSONSerialization.jsonObject(with: pData) as? [String: Any] {
            productDict = dict
        } else {
            productDict = nil
        }
        guard let prod = productDict else { return nil }

        var result = NextDataProduct()
        result.name = (prod["name"] as? String) ?? (prod["marketingName"] as? String)
        result.sku = prod["id"] as? String
        result.description = prod["description"] as? String

        if let p = prod["discountPrice"] as? Double, p > 0 {
            result.price = p
        } else if let p = prod["price"] as? Double, p > 0 {
            result.price = p
        } else if let p = prod["price"] as? NSNumber, p.doubleValue > 0 {
            result.price = p.doubleValue
        }
        if let cur = prod["currencyCode"] as? String {
            result.currency = CurrencyCode(rawValue: cur.uppercased())
        }

        // 解析克重，例如 "585g / 1 lb 4.6 oz"
        if let weightDict = prod["weight"] as? [String: Any],
           let wVal = weightDict["value"] as? String,
           let wRegex = try? NSRegularExpression(pattern: "([0-9]{2,4})\\s*g", options: [.caseInsensitive]) {
            let wNS = wVal as NSString
            if let wm = wRegex.firstMatch(in: wVal, range: NSRange(location: 0, length: wNS.length)) {
                result.weightGrams = Int(wNS.substring(with: wm.range(at: 1)))
            }
        }

        // 读取 URL 中的 ?colour=773 或 ?color=...
        let queryColourID = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { ["colour", "color", "colourid", "colorid"].contains($0.name.lowercased()) })?
            .value
        let fallbackColourID = (prod["selectedColourId"] as? String) ?? (prod["selectedColourId"] as? NSNumber)?.stringValue
        let targetColourID = queryColourID ?? fallbackColourID

        if let colourOptions = prod["colourOptions"] as? [[String: Any]] {
            var parsedColors: [GearColor] = []
            for opt in colourOptions {
                let optID = (opt["id"] as? String) ?? (opt["id"] as? NSNumber)?.stringValue ?? ""
                let heroImg = ((opt["heroImage"] as? [String: Any])?["image"] as? [String: Any])
                let label = (opt["label"] as? String)
                    ?? (opt["name"] as? String)
                    ?? (heroImg?["alt"] as? String)
                    ?? ""
                let hex = (opt["hexCode"] as? String) ?? "#1C1E22"
                let imgURL = heroImg?["url"] as? String
                guard !label.isEmpty else { continue }
                let gearColor = GearColor(name: label, hex: hex, imageURL: imgURL)
                parsedColors.append(gearColor)
                if let target = targetColourID, !target.isEmpty,
                   (optID.caseInsensitiveCompare(target) == .orderedSame || label.caseInsensitiveCompare(target) == .orderedSame) {
                    result.selectedColor = gearColor
                    if let imgURL, !imgURL.isEmpty {
                        result.imageURL = imgURL
                    }
                }
            }
            result.officialColors = parsedColors
            if result.selectedColor == nil, let first = parsedColors.first {
                result.selectedColor = first
                result.imageURL = result.imageURL ?? first.imageURL
            }
        }

        return result
    }

    // MARK: - JSON-LD & Meta 解析内部工具

    private struct JSONLDProduct {
        var name: String?
        var brand: String?
        var sku: String?
        var description: String?
        var price: Double?
        var currency: CurrencyCode?
        var imageURL: String?
        var color: String?
    }

    private static func extractProductJSONLD(from html: String) -> JSONLDProduct? {
        guard let regex = try? NSRegularExpression(
            pattern: "<script[^>]*type=[\"']application/ld\\+json[\"'][^>]*>([\\s\\S]*?)</script>",
            options: [.caseInsensitive]
        ) else { return nil }

        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        for match in matches {
            guard match.numberOfRanges >= 2 else { continue }
            let rawJSON = ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let data = rawJSON.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) else { continue }
            if let product = findProductDict(in: obj) {
                return decodeProductDict(product)
            }
        }
        return nil
    }

    private static func findProductDict(in obj: Any) -> [String: Any]? {
        if let dict = obj as? [String: Any] {
            if let type = dict["@type"] as? String, type.lowercased().contains("product") {
                return dict
            }
            if let types = dict["@type"] as? [String], types.contains(where: { $0.lowercased().contains("product") }) {
                return dict
            }
            if let graph = dict["@graph"] as? [Any] {
                for node in graph {
                    if let found = findProductDict(in: node) { return found }
                }
            }
        } else if let arr = obj as? [Any] {
            for node in arr {
                if let found = findProductDict(in: node) { return found }
            }
        }
        return nil
    }

    private static func decodeProductDict(_ dict: [String: Any]) -> JSONLDProduct {
        var result = JSONLDProduct()
        result.name = dict["name"] as? String
        result.description = dict["description"] as? String
        result.sku = (dict["sku"] as? String) ?? (dict["mpn"] as? String) ?? (dict["productID"] as? String)
        result.color = dict["color"] as? String

        if let brandStr = dict["brand"] as? String {
            result.brand = brandStr
        } else if let brandDict = dict["brand"] as? [String: Any] {
            result.brand = brandDict["name"] as? String
        }

        if let img = dict["image"] as? String {
            result.imageURL = img
        } else if let imgArr = dict["image"] as? [Any], let first = imgArr.first {
            if let s = first as? String {
                result.imageURL = s
            } else if let d = first as? [String: Any] {
                result.imageURL = d["url"] as? String
            }
        } else if let imgDict = dict["image"] as? [String: Any] {
            result.imageURL = imgDict["url"] as? String
        }

        // 解析 offers（可能是字典或数组）
        var offerDict: [String: Any]?
        if let o = dict["offers"] as? [String: Any] {
            offerDict = o
        } else if let oArr = dict["offers"] as? [[String: Any]] {
            offerDict = oArr.first
        }
        if let offerDict {
            if let p = offerDict["price"] as? Double {
                result.price = p
            } else if let p = offerDict["price"] as? NSNumber {
                result.price = p.doubleValue
            } else if let pStr = offerDict["price"] as? String {
                result.price = parsePrice(pStr)
            } else if let lp = offerDict["lowPrice"] {
                result.price = parsePrice("\(lp)")
            }
            if let c = offerDict["priceCurrency"] as? String {
                result.currency = CurrencyCode(rawValue: c.uppercased())
            }
        }

        return result
    }

    private static func extractMetaTags(from html: String) -> [String: String] {
        var result: [String: String] = [:]
        guard let metaRegex = try? NSRegularExpression(pattern: "<meta\\s+[^>]*>", options: [.caseInsensitive]),
              let attrRegex = try? NSRegularExpression(pattern: "([a-zA-Z_:.-]+)\\s*=\\s*[\"']([^\"']*)[\"']", options: []) else {
            return result
        }
        let ns = html as NSString
        for match in metaRegex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let tag = ns.substring(with: match.range)
            let tagNS = tag as NSString
            var attrs: [String: String] = [:]
            for am in attrRegex.matches(in: tag, range: NSRange(location: 0, length: tagNS.length)) {
                let k = tagNS.substring(with: am.range(at: 1)).lowercased()
                let v = HTMLEntityDecoder.decode(tagNS.substring(with: am.range(at: 2)))
                attrs[k] = v
            }
            if let key = (attrs["property"] ?? attrs["name"])?.lowercased(),
               let content = attrs["content"],
               !content.trimmingCharacters(in: .whitespaces).isEmpty {
                result[key] = content.trimmingCharacters(in: .whitespaces)
            }
        }
        return result
    }

    private static func extractTitleTag(from html: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "<title[^>]*>([\\s\\S]*?)</title>", options: [.caseInsensitive]) else {
            return nil
        }
        let ns = html as NSString
        guard let match = regex.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges >= 2 else { return nil }
        return HTMLEntityDecoder.decode(ns.substring(with: match.range(at: 1))).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parsePrice(_ raw: String) -> Double? {
        let cleaned = raw.replacingOccurrences(of: ",", with: "")
        guard let regex = try? NSRegularExpression(pattern: "([0-9]+(?:\\.[0-9]{1,2})?)") else { return nil }
        let ns = cleaned as NSString
        guard let match = regex.firstMatch(in: cleaned, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let val = Double(ns.substring(with: match.range(at: 1)))
        if let val, val > 0 && val < 500_000 { return val }
        return nil
    }

    private static func fallbackExtractPrice(from text: String, defaultCurrency: inout CurrencyCode) -> Double? {
        let patterns: [(pattern: String, currency: CurrencyCode)] = [
            ("(?:¥|￥|RMB|CNY)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)", .CNY),
            ("(?:US\\$|\\$|USD)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)", .USD),
            ("(?:€|EUR)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)", .EUR),
            ("(?:£|GBP)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)", .GBP),
            ("(?:HK\\$)\\s*([0-9,]+(?:\\.[0-9]{1,2})?)", .HKD)
        ]
        let ns = text as NSString
        for entry in patterns {
            if let regex = try? NSRegularExpression(pattern: entry.pattern, options: [.caseInsensitive]),
               let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
               let val = parsePrice(ns.substring(with: match.range(at: 1))) {
                defaultCurrency = entry.currency
                return val
            }
        }
        return nil
    }

    private static func guessBrand(from url: URL) -> String {
        let host = (url.host ?? "").lowercased()
        let known: [(String, String)] = [
            ("arcteryx", "Arc'teryx 始祖鸟"),
            ("patagonia", "Patagonia 巴塔哥尼亚"),
            ("salomon", "Salomon 萨洛蒙"),
            ("thenorthface", "The North Face 北面"),
            ("uniqlo", "Uniqlo 优衣库"),
            ("descente", "Descente"),
            ("nike", "Nike"),
            ("newbalance", "New Balance"),
            ("klattermusen", "Klättermusen 攀山鼠"),
            ("montbell", "Montbell"),
            ("hoka", "HOKA"),
            ("muji", "MUJI 无印良品"),
            ("cos.com", "COS"),
            ("gramicci", "Gramicci"),
            ("icebreaker", "Icebreaker"),
            ("lululemon", "lululemon"),
            ("goldwin", "Goldwin"),
            ("mammut", "Mammut 猛犸象"),
            ("norrona", "Norrøna 老人头")
        ]
        for (domain, name) in known where host.contains(domain) {
            return name
        }
        return ""
    }

    private static func guessBrand(fromText text: String) -> String {
        let lower = text.lowercased()
        let candidates: [(String, String)] = [
            ("始祖鸟", "Arc'teryx 始祖鸟"),
            ("arc'teryx", "Arc'teryx 始祖鸟"),
            ("arcteryx", "Arc'teryx 始祖鸟"),
            ("patagonia", "Patagonia 巴塔哥尼亚"),
            ("巴塔", "Patagonia 巴塔哥尼亚"),
            ("salomon", "Salomon 萨洛蒙"),
            ("萨洛蒙", "Salomon 萨洛蒙"),
            ("优衣库", "Uniqlo 优衣库"),
            ("uniqlo", "Uniqlo 优衣库"),
            ("北面", "The North Face 北面"),
            ("north face", "The North Face 北面"),
            ("迪桑特", "Descente"),
            ("montbell", "Montbell"),
            ("hoka", "HOKA"),
            ("nike", "Nike"),
            ("new balance", "New Balance")
        ]
        for (key, value) in candidates where lower.contains(key) {
            return value
        }
        return ""
    }

    private static func guessCurrency(from url: URL) -> CurrencyCode {
        let full = url.absoluteString.lowercased()
        if full.contains(".cn") || full.contains("/zh-cn/") || full.contains("tmall") || full.contains("jd.com") {
            return .CNY
        } else if full.contains("/en-gb/") || full.contains(".co.uk") {
            return .GBP
        } else if full.contains("/eu/") || full.contains(".de") || full.contains(".fr") {
            return .EUR
        } else if full.contains(".jp") || full.contains("/ja/") {
            return .JPY
        } else if full.contains("/zh-hk/") || full.contains(".hk") {
            return .HKD
        } else if full.contains("/en-us/") || full.contains("/us/") || full.contains(".com") {
            return .USD
        }
        return .CNY
    }

    private static func cleanTitle(_ raw: String, brand: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in [" | ", " - ", " — "] {
            if let range = cleaned.range(of: separator) {
                let left = String(cleaned[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let right = String(cleaned[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !left.isEmpty && (right.lowercased().contains(brand.lowercased().split(separator: " ").first ?? "") || right.count <= left.count) {
                    cleaned = left
                }
            }
        }
        return cleaned
    }

    private static func extractTitleFromURLPath(_ url: URL) -> String {
        let last = url.pathComponents
            .filter { $0 != "/" && !$0.isEmpty && !$0.lowercased().hasSuffix(".html") }
            .last ?? url.lastPathComponent
        return last
            .replacingOccurrences(of: ".html", with: "")
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }

    private static func extractFabricHint(from text: String) -> String {
        let lower = text.lowercased()
        let hints: [(String, String)] = [
            ("gore-tex pro", "GORE-TEX Pro 3L"),
            ("gore-tex", "GORE-TEX 防水透气膜"),
            ("coreloft", "Coreloft 保暖棉"),
            ("primaloft", "PrimaLoft 化纤棉"),
            ("polartec", "Polartec 抓绒"),
            ("850", "850FP 高蓬松鹅绒"),
            ("700", "700FP 羽绒"),
            ("merino", "美利奴羊毛"),
            ("vibram", "Vibram 耐磨防滑大底"),
            ("cordura", "Cordura 耐磨织物")
        ]
        for (k, v) in hints where lower.contains(k) {
            return v
        }
        return ""
    }

    private static func matchCatalogEntry(title: String, brand: String, urlPath: String) -> GearCatalogEntry? {
        let combined = "\(brand) \(title) \(urlPath)".lowercased()
        for entry in GearCatalogService.allEntries {
            let entrySlug = entry.name.lowercased()
            let nameMatches = combined.contains(entrySlug)
            if nameMatches {
                let brandAliases = entry.brand.lowercased()
                    .components(separatedBy: .whitespacesAndNewlines)
                    .filter { !$0.isEmpty }
                let keywordMatches = entry.keywords.contains { keyword in
                    combined.contains(keyword.lowercased())
                }
                let brandMatches = brandAliases.contains { combined.contains($0) }
                if brandMatches || keywordMatches {
                    return entry
                }
            }
            if !entry.modelCode.isEmpty && entry.modelCode.count >= 5 && combined.contains(entry.modelCode.lowercased()) {
                return entry
            }
        }
        return nil
    }
}
