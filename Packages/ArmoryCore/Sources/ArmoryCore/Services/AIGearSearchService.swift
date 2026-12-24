import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct AIGearConfig: Sendable, Equatable {
    public var baseURL: String
    public var model: String
    public var apiKey: String

    public init(
        baseURL: String = "https://generativelanguage.googleapis.com/v1beta",
        model: String = "gemini-2.5-flash",
        apiKey: String = ""
    ) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
    }

    public var isConfigured: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var isGeminiHost: Bool {
        guard let host = URLComponents(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines))?.host?.lowercased() else {
            return false
        }
        return host == "generativelanguage.googleapis.com"
    }

    public static let presets: [(label: String, baseURL: String, model: String)] = [
        ("Gemini 2.5 Flash", "https://generativelanguage.googleapis.com/v1beta", "gemini-2.5-flash"),
        ("Gemini 2.5 Pro", "https://generativelanguage.googleapis.com/v1beta", "gemini-2.5-pro"),
        ("DeepSeek", "https://api.deepseek.com/v1", "deepseek-chat"),
        ("通义千问", "https://dashscope.aliyuncs.com/compatible-mode/v1", "qwen-plus"),
        ("OpenAI", "https://api.openai.com/v1", "gpt-4o-mini")
    ]
}

/// 从 AI 接口拉取到的模型元数据与能力属性
public struct AIModelInfo: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var rawName: String
    public var displayName: String
    public var version: String?
    public var description: String?
    public var inputTokenLimit: Int?
    public var outputTokenLimit: Int?
    public var supportedMethods: [String]
    public var temperature: Double?
    public var topP: Double?
    public var topK: Int?
    public var maxTemperature: Double?
    public var thinking: Bool?

    public init(
        id: String,
        rawName: String,
        displayName: String,
        version: String? = nil,
        description: String? = nil,
        inputTokenLimit: Int? = nil,
        outputTokenLimit: Int? = nil,
        supportedMethods: [String] = [],
        temperature: Double? = nil,
        topP: Double? = nil,
        topK: Int? = nil,
        maxTemperature: Double? = nil,
        thinking: Bool? = nil
    ) {
        self.id = id
        self.rawName = rawName
        self.displayName = displayName
        self.version = version
        self.description = description
        self.inputTokenLimit = inputTokenLimit
        self.outputTokenLimit = outputTokenLimit
        self.supportedMethods = supportedMethods
        self.temperature = temperature
        self.topP = topP
        self.topK = topK
        self.maxTemperature = maxTemperature
        self.thinking = thinking
    }

    public static func formatTokenCount(_ count: Int?) -> String {
        guard let count, count > 0 else { return "—" }
        if count >= 1_000_000 {
            let m = Double(count) / 1_048_576.0
            return m >= 0.95 ? String(format: "%.1fM", m) : "\(count / 1000)K"
        }
        if count >= 1024 {
            return "\(count / 1024)K"
        }
        return "\(count)"
    }
}

public enum AIGearSearchService {
    public enum SearchError: LocalizedError, Equatable {
        case invalidConfiguration
        case invalidResponse
        case requestFailed(Int, String? = nil)

        public var errorDescription: String? {
            switch self {
            case .invalidConfiguration:
                return "请配置有效的 HTTPS 接口、模型和 API Key。"
            case .invalidResponse:
                return "AI 返回的数据无法解析，请重试或切换模型。"
            case .requestFailed(let status, let detail):
                if let detail, !detail.isEmpty {
                    return "AI 请求失败（HTTP \(status)）：\(detail)"
                }
                return "AI 请求失败（HTTP \(status)）。"
            }
        }
    }

    // MARK: - OpenAI-compatible DTOs

    private struct Message: Codable {
        let role: String
        let content: String
    }

    private struct OpenAIRequest: Encodable {
        let model: String
        let messages: [Message]
    }

    private struct OpenAIResponse: Decodable {
        struct Choice: Decodable { let message: Message }
        let choices: [Choice]
    }

    private struct OpenAIModelsResponse: Decodable {
        struct Item: Decodable {
            let id: String
            let owned_by: String?
        }
        let data: [Item]
    }

    // MARK: - Gemini Native REST DTOs

    private struct GeminiGenerateRequest: Encodable {
        struct Part: Encodable { let text: String }
        struct Content: Encodable {
            let role: String?
            let parts: [Part]
        }
        struct GenerationConfig: Encodable {
            let responseMimeType: String?
            let temperature: Double
        }
        struct GoogleSearchTool: Encodable {
            struct Empty: Encodable {}
            let google_search: Empty
        }
        let systemInstruction: Content
        let contents: [Content]
        let tools: [GoogleSearchTool]?
        let generationConfig: GenerationConfig
    }

    private struct GeminiGenerateResponse: Decodable {
        struct Candidate: Decodable {
            struct Content: Decodable {
                struct Part: Decodable { let text: String? }
                let parts: [Part]?
            }
            struct GroundingMetadata: Decodable {
                struct Chunk: Decodable {
                    struct Web: Decodable { let uri: String? }
                    let web: Web?
                }
                let groundingChunks: [Chunk]?
            }
            let content: Content?
            let groundingMetadata: GroundingMetadata?
        }
        let candidates: [Candidate]?
    }

    private struct GeminiModelsResponse: Decodable {
        struct Item: Decodable {
            let name: String
            let version: String?
            let displayName: String?
            let description: String?
            let inputTokenLimit: Int?
            let outputTokenLimit: Int?
            let supportedGenerationMethods: [String]?
            let temperature: Double?
            let topP: Double?
            let topK: Int?
            let maxTemperature: Double?
            let thinking: Bool?
        }
        let models: [Item]?
    }

    private struct APIErrorEnvelope: Decodable {
        struct Inner: Decodable { let message: String? }
        let error: Inner?
    }

    private struct DraftColor: Decodable {
        let name: String
        let hex: String
    }

    private struct Draft: Decodable {
        let name: String
        let brand: String?
        let modelCode: String?
        let fabricDetail: String?
        let weightGrams: Int?
        let retailPriceCNY: Double?
        let warmth: Int?
        let waterproof: Int?
        let windproof: Int?
        let breathability: Int?
        let mobility: Int?
        let versatility: Int?
        let minC: Double?
        let maxC: Double?
        let primaryColorName: String?
        let primaryColorHex: String?
        let availableColors: [DraftColor]?
        let officialURL: String?
        let imageURL: String?
        let summary: String?
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    // MARK: - 自动获取可用模型列表及属性

    public static func fetchModels(config: AIGearConfig, session: URLSession = .shared) async throws -> [AIModelInfo] {
        let apiKey = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty,
              let components = validatedBaseComponents(config.baseURL) else {
            throw SearchError.invalidConfiguration
        }

        if config.isGeminiHost {
            return try await fetchGeminiModels(baseComponents: components, apiKey: apiKey, session: session)
        } else {
            return try await fetchOpenAIModels(baseComponents: components, apiKey: apiKey, session: session)
        }
    }

    private static func fetchGeminiModels(
        baseComponents: URLComponents,
        apiKey: String,
        session: URLSession
    ) async throws -> [AIModelInfo] {
        var comps = baseComponents
        comps.path = "/v1beta/models"
        comps.queryItems = [URLQueryItem(name: "pageSize", value: "100")]
        guard let url = comps.url else { throw SearchError.invalidConfiguration }

        var request = URLRequest(url: url, timeoutInterval: 25)
        request.httpMethod = "GET"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw SearchError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            throw SearchError.requestFailed(http.statusCode, extractErrorMessage(from: data))
        }

        let decoded = try JSONDecoder().decode(GeminiModelsResponse.self, from: data)
        let items = (decoded.models ?? []).compactMap { item -> AIModelInfo? in
            let methods = item.supportedGenerationMethods ?? []
            guard methods.isEmpty || methods.contains("generateContent") else { return nil }
            let cleanID = stripModelsPrefix(item.name)
            return AIModelInfo(
                id: cleanID,
                rawName: item.name,
                displayName: item.displayName ?? cleanID,
                version: item.version,
                description: item.description,
                inputTokenLimit: item.inputTokenLimit,
                outputTokenLimit: item.outputTokenLimit,
                supportedMethods: methods,
                temperature: item.temperature,
                topP: item.topP,
                topK: item.topK,
                maxTemperature: item.maxTemperature,
                thinking: item.thinking
            )
        }
        return items.sorted { lhs, rhs in
            // 优先把 gemini-2.5 系列排在前面
            let lScore = modelSortPriority(lhs.id)
            let rScore = modelSortPriority(rhs.id)
            if lScore != rScore { return lScore < rScore }
            return lhs.id < rhs.id
        }
    }

    private static func fetchOpenAIModels(
        baseComponents: URLComponents,
        apiKey: String,
        session: URLSession
    ) async throws -> [AIModelInfo] {
        var comps = baseComponents
        let path = comps.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("models") {
            comps.path = "/" + path
        } else {
            comps.path = "/" + (path.isEmpty ? "" : path + "/") + "models"
        }
        guard let url = comps.url else { throw SearchError.invalidConfiguration }

        var request = URLRequest(url: url, timeoutInterval: 25)
        request.httpMethod = "GET"
        request.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw SearchError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            throw SearchError.requestFailed(http.statusCode, extractErrorMessage(from: data))
        }

        let decoded = try JSONDecoder().decode(OpenAIModelsResponse.self, from: data)
        return decoded.data.map { item in
            AIModelInfo(
                id: item.id,
                rawName: item.id,
                displayName: item.id,
                description: item.owned_by.map { "提供方：\($0)" }
            )
        }.sorted { $0.id < $1.id }
    }

    // MARK: - AI 搜索装备参数

    public static func searchGear(query: String, config: AIGearConfig, session: URLSession = .shared) async throws -> GearItem {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard config.isConfigured, !query.isEmpty,
              let baseComponents = validatedBaseComponents(config.baseURL) else {
            throw SearchError.invalidConfiguration
        }

        let prompt = """
        Return only a JSON object describing the requested clothing or gear. Use keys:
        name, brand, modelCode, fabricDetail, weightGrams, retailPriceCNY, warmth, waterproof, windproof, breathability, mobility, versatility, minC, maxC, primaryColorName, primaryColorHex, availableColors, officialURL, imageURL, summary.
        - Scores are integers 0-100, temperatures are Celsius, retailPriceCNY is approximate CNY retail price.
        - primaryColorName and primaryColorHex must match the official colorway (if user specified a color in query, pick that colorway; otherwise pick the iconic official flagship colorway, e.g. "Black 曜石黑" "#1C1E22" or "Forage 军绿" "#4B5644").
        - availableColors is an array of 3-6 real official colorways for this model, each {"name": "OfficialName 中文色名", "hex": "#RRGGBB"}.
        - officialURL is the real official product page URL if known (or null). imageURL is a direct product image URL only if known with certainty (otherwise null, do not invent broken URLs).
        - Use null for unknown values. Do not invent a weight. Write summary in concise Chinese.
        """

        let rawContent: String
        var groundedURL: String?
        if config.isGeminiHost {
            let res = try await callGeminiNative(
                query: query,
                prompt: prompt,
                baseComponents: baseComponents,
                model: config.model,
                apiKey: config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                session: session
            )
            rawContent = res.text
            groundedURL = res.groundedOfficialURL
        } else {
            rawContent = try await callOpenAICompatible(
                query: query,
                prompt: prompt,
                baseComponents: baseComponents,
                model: config.model,
                apiKey: config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                session: session
            )
        }

        var item = try parseDraftJSON(rawContent, query: query)
        if item.sourceURL == nil, let groundedURL {
            item.sourceURL = groundedURL
        }
        return item
    }

    private static func callGeminiNative(
        query: String,
        prompt: String,
        baseComponents: URLComponents,
        model: String,
        apiKey: String,
        session: URLSession
    ) async throws -> (text: String, groundedOfficialURL: String?) {
        let modelID = stripModelsPrefix(model.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !modelID.isEmpty else { throw SearchError.invalidConfiguration }

        var comps = baseComponents
        comps.path = "/v1beta/models/\(modelID):generateContent"
        guard let url = comps.url else { throw SearchError.invalidConfiguration }

        // 优先启用 Google Search Grounding 以获取真实官网链接、最新配色与图片；若模型不支持（HTTP 400）则自动回退到纯 JSON 模式
        let groundedPayload = GeminiGenerateRequest(
            systemInstruction: .init(role: nil, parts: [.init(text: prompt)]),
            contents: [.init(role: "user", parts: [.init(text: query)])],
            tools: [.init(google_search: .init())],
            generationConfig: .init(responseMimeType: nil, temperature: 0.2)
        )

        if let res = try await executeGeminiRequest(url: url, apiKey: apiKey, payload: groundedPayload, session: session, allowFallbackOn400: true) {
            return res
        }

        let fallbackPayload = GeminiGenerateRequest(
            systemInstruction: .init(role: nil, parts: [.init(text: prompt)]),
            contents: [.init(role: "user", parts: [.init(text: query)])],
            tools: nil,
            generationConfig: .init(responseMimeType: "application/json", temperature: 0.2)
        )
        guard let fallbackRes = try await executeGeminiRequest(url: url, apiKey: apiKey, payload: fallbackPayload, session: session, allowFallbackOn400: false) else {
            throw SearchError.invalidResponse
        }
        return fallbackRes
    }

    private static func executeGeminiRequest(
        url: URL,
        apiKey: String,
        payload: GeminiGenerateRequest,
        session: URLSession,
        allowFallbackOn400: Bool
    ) async throws -> (text: String, groundedOfficialURL: String?)? {
        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw SearchError.invalidResponse }
        if allowFallbackOn400 && http.statusCode == 400 {
            return nil
        }
        guard (200...299).contains(http.statusCode) else {
            throw SearchError.requestFailed(http.statusCode, extractErrorMessage(from: data))
        }

        let decoded = try JSONDecoder().decode(GeminiGenerateResponse.self, from: data)
        let candidate = decoded.candidates?.first
        let text = candidate?.content?.parts?.compactMap(\.text).joined(separator: "\n") ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SearchError.invalidResponse
        }
        let groundedURL = candidate?.groundingMetadata?.groundingChunks?
            .compactMap { $0.web?.uri }
            .first(where: { $0.hasPrefix("https://") && !$0.contains("vertexaisearch.cloud.google.com") })
        return (text, groundedURL)
    }

    private static func callOpenAICompatible(
        query: String,
        prompt: String,
        baseComponents: URLComponents,
        model: String,
        apiKey: String,
        session: URLSession
    ) async throws -> String {
        var comps = baseComponents
        let path = comps.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("chat/completions") {
            comps.path = "/" + path
        } else {
            comps.path = "/" + (path.isEmpty ? "" : path + "/") + "chat/completions"
        }
        guard let url = comps.url else { throw SearchError.invalidConfiguration }

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(OpenAIRequest(
            model: model.trimmingCharacters(in: .whitespacesAndNewlines),
            messages: [
                Message(role: "system", content: prompt),
                Message(role: "user", content: query)
            ]
        ))

        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw SearchError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            throw SearchError.requestFailed(http.statusCode, extractErrorMessage(from: data))
        }
        guard let content = try JSONDecoder().decode(OpenAIResponse.self, from: data).choices.first?.message.content else {
            throw SearchError.invalidResponse
        }
        return content
    }

    private static func parseDraftJSON(_ content: String, query: String) throws -> GearItem {
        let cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let json: String
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start <= end {
            json = String(cleaned[start...end])
        } else {
            json = cleaned
        }

        guard let jsonData = json.data(using: .utf8),
              let draft = try? JSONDecoder().decode(Draft.self, from: jsonData),
              !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SearchError.invalidResponse
        }

        let inferred = AttributeInferrer.infer(
            from: [query, draft.name, draft.brand ?? "", draft.fabricDetail ?? ""].joined(separator: " "),
            priceCNY: draft.retailPriceCNY
        )
        let officialColors: [GearColor] = (draft.availableColors ?? []).compactMap { entry in
            let trimmedName = entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { return nil }
            return GearColor(name: trimmedName, hex: entry.hex)
        }

        let primaryColor: GearColor
        if let hex = draft.primaryColorHex, !hex.trimmingCharacters(in: .whitespaces).isEmpty {
            let colorName = draft.primaryColorName?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let colorName, !colorName.isEmpty {
                primaryColor = GearColor(name: colorName, hex: hex)
            } else {
                primaryColor = GearColor.closestNamed(toHex: hex)
            }
        } else if let firstOfficial = officialColors.first {
            primaryColor = firstOfficial
        } else {
            primaryColor = inferred.inferredColor ?? GearColor(name: "曜石黑", hex: "#1C1E22")
        }

        let mergedOfficialColors: [GearColor]?
        if !officialColors.isEmpty {
            let hasPrimary = officialColors.contains { $0.hex.caseInsensitiveCompare(primaryColor.hex) == .orderedSame }
            mergedOfficialColors = hasPrimary ? officialColors : [primaryColor] + officialColors
        } else {
            mergedOfficialColors = nil
        }

        let cleanOfficialURL = draft.officialURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let validOfficialURL = (cleanOfficialURL?.hasPrefix("http") == true) ? cleanOfficialURL : nil
        let cleanImageURL = draft.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let validImageURL = (cleanImageURL?.hasPrefix("http") == true) ? cleanImageURL : nil

        let price = max(0, draft.retailPriceCNY ?? 0)
        return GearItem(
            name: draft.name,
            brand: draft.brand ?? "",
            modelCode: draft.modelCode ?? "",
            slot: inferred.slot,
            rarity: inferred.rarity,
            primaryColor: primaryColor,
            officialColors: mergedOfficialColors,
            remoteImageURL: validImageURL,
            stats: GearStats(
                warmth: draft.warmth ?? inferred.stats.warmth,
                waterproof: draft.waterproof ?? inferred.stats.waterproof,
                windproof: draft.windproof ?? inferred.stats.windproof,
                breathability: draft.breathability ?? inferred.stats.breathability,
                mobility: draft.mobility ?? inferred.stats.mobility,
                versatility: draft.versatility ?? inferred.stats.versatility
            ),
            tempRange: TempRange(
                minC: draft.minC ?? inferred.tempRange.minC,
                maxC: draft.maxC ?? inferred.tempRange.maxC
            ),
            material: inferred.material,
            fabricDetail: draft.fabricDetail ?? "",
            weightGrams: draft.weightGrams.flatMap { $0 > 0 ? $0 : nil },
            perks: inferred.perks,
            styles: inferred.styles,
            scenes: inferred.scenes,
            seasons: inferred.seasons,
            purchasePrice: price,
            retailPrice: price > 0 ? price : nil,
            currency: .CNY,
            sourceURL: validOfficialURL,
            notes: draft.summary ?? ""
        )
    }

    /// 尝试从装备的官网链接补充拉取商品主图与全量官方配色；若官网售罄/404，自动回退到本地百科与授权户外店商品库
    public static func enrichImageFromOfficialURL(for item: GearItem, session: URLSession = .shared) async -> GearItem {
        var updated = item
        if let urlStr = updated.sourceURL, !urlStr.isEmpty,
           let parsed = try? await ProductURLParser.fetchAndParse(urlString: urlStr, session: session) {
            if updated.remoteImageURL == nil, let img = parsed.imageURL, !img.isEmpty {
                updated.remoteImageURL = img
            }
            if let fetchedColors = parsed.suggestedItem.officialColors, !fetchedColors.isEmpty {
                updated.officialColors = fetchedColors
                if let match = fetchedColors.first(where: { $0.name.localizedCaseInsensitiveContains(updated.primaryColor.name) || updated.primaryColor.name.localizedCaseInsensitiveContains($0.name) }) {
                    updated.primaryColor = match
                    if let img = match.imageURL { updated.remoteImageURL = img }
                }
            }
        }
        // 兜底 1：检查本地百科是否已有对应官方图与离线内置图
        if updated.remoteImageURL == nil || updated.bundledImageName == nil {
            let hits = GearCatalogService.search(query: updated.name)
            if let hit = hits.first {
                if updated.bundledImageName == nil {
                    updated.bundledImageName = hit.bundledImageName ?? hit.defaultColors.first?.bundledImageName
                }
                if updated.remoteImageURL == nil, let catalogImg = hit.imageURL ?? hit.defaultColors.first?.imageURL {
                    updated.remoteImageURL = catalogImg
                }
                if updated.officialColors == nil || updated.officialColors?.isEmpty == true {
                    updated.officialColors = hit.defaultColors
                }
            }
        }
        // 兜底 2：官网售罄或冷门型号时，向授权户外/服饰零售商公开商品接口做严格标题匹配拉图
        if updated.remoteImageURL == nil {
            if let img = await searchAuthorizedStoreImage(brand: updated.brand, name: updated.name, session: session) {
                updated.remoteImageURL = img
            }
        }
        return updated
    }

    private struct ShopifySuggestResponse: Decodable {
        struct Resources: Decodable {
            struct Results: Decodable {
                struct Product: Decodable {
                    struct FeaturedImage: Decodable { let url: String? }
                    let title: String?
                    let image: String?
                    let featured_image: FeaturedImage?
                }
                let products: [Product]?
            }
            let results: Results?
        }
        let resources: Resources?
    }

    private static func searchAuthorizedStoreImage(brand: String, name: String, session: URLSession) async -> String? {
        let englishBrand = brand.components(separatedBy: " ").first(where: { $0.range(of: "[A-Za-z]", options: .regularExpression) != nil }) ?? ""
        let query = [englishBrand, name].filter { !$0.isEmpty }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty,
              let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }

        // 提取有效英文/数字关键词做严格标题匹配，防止拿到无关图片
        let tokens = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 2 && !["men", "mens", "women", "womens", "the", "jacket", "hoody", "hoodie", "pant", "shirt"].contains($0) }

        let stores = [
            "www.outsidersstore.com",
            "www.urbanindustry.co.uk",
            "www.evo.com",
            "kith.com",
            "sneakerpolitics.com",
            "www.suburban.com.hk"
        ]

        for host in stores {
            guard let url = URL(string: "https://\(host)/search/suggest.json?q=\(encoded)&resources%5Btype%5D=product&resources%5Blimit%5D=5") else { continue }
            var req = URLRequest(url: url, timeoutInterval: 5)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
            guard let (data, resp) = try? await session.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let decoded = try? JSONDecoder().decode(ShopifySuggestResponse.self, from: data),
                  let products = decoded.resources?.results?.products else {
                continue
            }
            for product in products {
                let title = (product.title ?? "").lowercased()
                let matchesAll = tokens.isEmpty ? !title.isEmpty : tokens.allSatisfy { title.contains($0) }
                guard matchesAll else { continue }
                if var img = product.image ?? product.featured_image?.url, !img.isEmpty {
                    if img.hasPrefix("//") { img = "https:" + img }
                    if img.hasPrefix("https://") { return img }
                }
            }
        }
        return nil
    }

    // MARK: - Helpers

    private static func validatedBaseComponents(_ raw: String) -> URLComponents? {
        guard let components = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "https",
              components.host != nil,
              components.user == nil,
              components.password == nil,
              components.query == nil,
              components.fragment == nil else {
            return nil
        }
        return components
    }

    private static func stripModelsPrefix(_ name: String) -> String {
        if name.hasPrefix("models/") {
            return String(name.dropFirst("models/".count))
        }
        return name
    }

    private static func modelSortPriority(_ id: String) -> Int {
        let lower = id.lowercased()
        if lower == "gemini-2.5-flash" { return 0 }
        if lower == "gemini-2.5-pro" { return 1 }
        if lower.hasPrefix("gemini-2.5") { return 2 }
        if lower.hasPrefix("gemini-2.0") { return 3 }
        if lower.hasPrefix("gemini-") { return 4 }
        return 5
    }

    private static func extractErrorMessage(from data: Data) -> String? {
        if let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
           let msg = envelope.error?.message, !msg.isEmpty {
            return String(msg.prefix(140))
        }
        return nil
    }
}
