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

/// 自动搜图返回的候选商品图
public struct ProductImageCandidate: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { imageURL }
    public var title: String
    public var imageURL: String
    public var thumbnailURL: String?
    public var sourceLabel: String
    public var score: Int

    public init(
        title: String,
        imageURL: String,
        thumbnailURL: String? = nil,
        sourceLabel: String,
        score: Int = 0
    ) {
        self.title = title
        self.imageURL = imageURL
        self.thumbnailURL = thumbnailURL
        self.sourceLabel = sourceLabel
        self.score = score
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
                    struct Web: Decodable {
                        let uri: String?
                        let title: String?
                    }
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
        let result = try await searchGearWithGroundings(query: query, config: config, session: session)
        return result.item
    }

    /// AI 搜索装备参数，同时保留 Gemini Google Search Grounding 命中的网页链接用于精准拉取商品主图
    public static func searchGearWithGroundings(
        query: String,
        config: AIGearConfig,
        session: URLSession = .shared
    ) async throws -> (item: GearItem, groundedURLs: [String]) {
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
        var groundedURLs: [String] = []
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
            groundedURLs = res.groundedURLs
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
        if item.sourceURL == nil,
           let directURL = groundedURLs.first(where: { !$0.contains("vertexaisearch.cloud.google.com") }) {
            item.sourceURL = directURL
        }
        return (item, groundedURLs)
    }

    private static func callGeminiNative(
        query: String,
        prompt: String,
        baseComponents: URLComponents,
        model: String,
        apiKey: String,
        session: URLSession
    ) async throws -> (text: String, groundedURLs: [String]) {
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
    ) async throws -> (text: String, groundedURLs: [String])? {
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
        let groundedURLs = (candidate?.groundingMetadata?.groundingChunks ?? [])
            .compactMap { $0.web?.uri }
            .filter { $0.hasPrefix("https://") || $0.hasPrefix("http://") }
        return (text, groundedURLs)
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

    /// 尝试从装备的官网链接、Gemini Grounding 网页、本地百科、全网商品图与授权户外店补充拉取商品主图与配色
    public static func enrichImageFromOfficialURL(
        for item: GearItem,
        groundedURLs: [String] = [],
        session: URLSession = .shared
    ) async -> GearItem {
        let res = await enrichItemWithCandidates(for: item, groundedURLs: groundedURLs, session: session)
        return res.item
    }

    /// 富化装备并返回按相关度排序的候选商品图列表（便于自动下载或让用户一键切换）
    public static func enrichItemWithCandidates(
        for item: GearItem,
        groundedURLs: [String] = [],
        session: URLSession = .shared
    ) async -> (item: GearItem, candidates: [ProductImageCandidate]) {
        var updated = item
        var candidates: [ProductImageCandidate] = []

        if let existingImg = updated.remoteImageURL, !existingImg.isEmpty {
            candidates.append(ProductImageCandidate(
                title: updated.displayTitle,
                imageURL: existingImg,
                sourceLabel: "AI 识别",
                score: 12
            ))
        }

        // Tier 1: 解析官网链接与 Gemini Grounding 网页（含 redirect 跳转）
        var pageURLs: [String] = []
        if let src = updated.sourceURL, !src.isEmpty {
            pageURLs.append(src)
        }
        for g in groundedURLs where !pageURLs.contains(g) {
            pageURLs.append(g)
        }
        for pageURL in pageURLs.prefix(4) {
            if let parsed = try? await ProductURLParser.fetchAndParse(urlString: pageURL, session: session) {
                if let img = parsed.imageURL, !img.isEmpty {
                    candidates.append(ProductImageCandidate(
                        title: parsed.title.isEmpty ? updated.displayTitle : parsed.title,
                        imageURL: img,
                        sourceLabel: "网页解析",
                        score: 15
                    ))
                    if updated.remoteImageURL == nil {
                        updated.remoteImageURL = img
                    }
                }
                if let fetchedColors = parsed.suggestedItem.officialColors, !fetchedColors.isEmpty {
                    if updated.officialColors == nil || updated.officialColors?.isEmpty == true {
                        updated.officialColors = fetchedColors
                    }
                    if let match = fetchedColors.first(where: {
                        $0.name.localizedCaseInsensitiveContains(updated.primaryColor.name) ||
                        updated.primaryColor.name.localizedCaseInsensitiveContains($0.name)
                    }) {
                        updated.primaryColor = match
                        if let img = match.imageURL {
                            updated.remoteImageURL = img
                            candidates.insert(ProductImageCandidate(
                                title: "\(updated.displayTitle) · \(match.name)",
                                imageURL: img,
                                sourceLabel: "官方配色",
                                score: 18
                            ), at: 0)
                        }
                    }
                }
                if updated.remoteImageURL != nil && candidates.count >= 2 {
                    break
                }
            }
        }

        // Tier 2: 检查本地百科是否已有对应官方图与离线内置图
        let hits = GearCatalogService.search(query: updated.name)
        if let hit = hits.first {
            if updated.bundledImageName == nil {
                updated.bundledImageName = hit.bundledImageName ?? hit.defaultColors.first?.bundledImageName
            }
            if let catalogImg = hit.imageURL ?? hit.defaultColors.first?.imageURL {
                candidates.append(ProductImageCandidate(
                    title: "\(hit.brand) \(hit.name)",
                    imageURL: catalogImg,
                    sourceLabel: "本地百科",
                    score: 14
                ))
                if updated.remoteImageURL == nil {
                    updated.remoteImageURL = catalogImg
                }
            }
            if updated.officialColors == nil || updated.officialColors?.isEmpty == true {
                updated.officialColors = hit.defaultColors
            }
        }

        // Tier 3 & 4: 若仍未拿到主图，自动调用全网移动端商品图检索 + 授权户外零售商接口
        if updated.remoteImageURL == nil {
            let webCandidates = await searchCandidateImages(
                for: updated,
                groundedURLs: [],
                includeOfficialFetch: false,
                session: session
            )
            candidates.append(contentsOf: webCandidates)
            if let best = webCandidates.first {
                updated.remoteImageURL = best.imageURL
            }
        }

        return (updated, deduplicateAndSort(candidates))
    }

    /// 供「自动获取图片」功能调用：全渠道并发检索当前装备的候选真实商品图（支持自定义关键词）
    public static func searchCandidateImages(
        for item: GearItem,
        customQuery: String? = nil,
        groundedURLs: [String] = [],
        includeOfficialFetch: Bool = true,
        session: URLSession = .shared
    ) async -> [ProductImageCandidate] {
        var collected: [ProductImageCandidate] = []

        // 1. 若有官网/来源链接，优先解析页面商品图
        if includeOfficialFetch {
            var urls: [String] = []
            if let src = item.sourceURL, !src.isEmpty { urls.append(src) }
            for g in groundedURLs where !urls.contains(g) { urls.append(g) }
            for u in urls.prefix(3) {
                if let parsed = try? await ProductURLParser.fetchAndParse(urlString: u, session: session),
                   let img = parsed.imageURL, !img.isEmpty {
                    collected.append(ProductImageCandidate(
                        title: parsed.title.isEmpty ? item.displayTitle : parsed.title,
                        imageURL: img,
                        sourceLabel: "官网解析",
                        score: 18
                    ))
                }
            }
        }

        // 2. 构造高质量商品图检索词（自动补齐中文品类提示，避免搜索词太泛）
        let searchQuery = buildProductImageQuery(for: item, customQuery: customQuery)
        if !searchQuery.isEmpty {
            let bingResults = await searchMobileBingImages(
                query: searchQuery,
                item: item,
                session: session
            )
            collected.append(contentsOf: bingResults)
        }

        // 3. 授权国际户外零售商公开商品库（适配始祖鸟/巴塔哥尼亚/萨洛蒙等英文型号）
        let storeResults = await searchAuthorizedStoreImages(
            brand: item.brand,
            name: customQuery?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? customQuery! : item.name,
            session: session
        )
        collected.append(contentsOf: storeResults)

        return Array(deduplicateAndSort(collected).prefix(12))
    }

    /// 生成适合电商/商品图检索的精准关键词
    public static func buildProductImageQuery(for item: GearItem, customQuery: String? = nil) -> String {
        if let custom = customQuery?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        var parts: [String] = []
        let cleanBrand = item.brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCode = item.modelCode.trimmingCharacters(in: .whitespacesAndNewlines)

        if !cleanBrand.isEmpty && !cleanName.localizedCaseInsensitiveContains(cleanBrand) {
            parts.append(cleanBrand)
        }
        if !cleanName.isEmpty {
            parts.append(cleanName)
        }
        if !cleanCode.isEmpty && !cleanName.localizedCaseInsensitiveContains(cleanCode) {
            parts.append(cleanCode)
        }

        let joined = parts.joined(separator: " ")
        let lower = joined.lowercased()
        // 若名称中缺少明确品类词，补一个精准品类锚点词以大幅提高命中率
        let slotHint: String?
        switch item.slot {
        case .bottom:
            slotHint = (lower.contains("裤") || lower.contains("pant") || lower.contains("short") || lower.contains("jean")) ? nil : "运动长裤"
        case .footwear:
            slotHint = (lower.contains("鞋") || lower.contains("shoe") || lower.contains("boot") || lower.contains("sneaker")) ? nil : "鞋"
        case .shell:
            slotHint = (lower.contains("衣") || lower.contains("外套") || lower.contains("夹克") || lower.contains("羽绒") || lower.contains("jacket") || lower.contains("hoody") || lower.contains("coat")) ? nil : "外套"
        case .bag:
            slotHint = (lower.contains("包") || lower.contains("pack") || lower.contains("bag")) ? nil : "背包"
        case .head:
            slotHint = (lower.contains("帽") || lower.contains("cap") || lower.contains("beanie") || lower.contains("toque")) ? nil : "帽子"
        default:
            slotHint = nil
        }
        if let slotHint {
            parts.append(slotHint)
        }
        return parts.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 解析移动端 Bing 商品图响应（供实机检索与单元测试复用）
    public static func parseMobileBingImageHTML(
        _ html: String,
        item: GearItem,
        query: String
    ) -> [ProductImageCandidate] {
        // 匹配每个商品卡片里的 m="{...&quot;murl&quot;:...}" JSON 载荷
        let pattern = #"\bm="([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return []
        }
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))

        struct BingMeta: Decodable {
            let t: String?
            let murl: String?
            let turl: String?
        }

        let blockedHostFragments = [
            "shetu66", "699pic", "qiantucdn", "nipic.com", "588ku.com",
            "ibaotu.com", "vcg.com", "veer.com", "istockphoto", "shutterstock"
        ]

        var results: [ProductImageCandidate] = []
        for match in matches {
            guard match.numberOfRanges >= 2 else { continue }
            let encodedJSON = ns.substring(with: match.range(at: 1))
            let decodedJSON = HTMLEntityDecoder.decode(encodedJSON)
            guard let data = decodedJSON.data(using: .utf8),
                  let meta = try? JSONDecoder().decode(BingMeta.self, from: data) else {
                continue
            }
            let rawURL = (meta.murl ?? meta.turl ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard rawURL.hasPrefix("https://") || rawURL.hasPrefix("http://") else { continue }
            let normalizedURL = rawURL.hasPrefix("http://") ? rawURL.replacingOccurrences(of: "http://", with: "https://") : rawURL
            let lowerURL = normalizedURL.lowercased()
            if blockedHostFragments.contains(where: { lowerURL.contains($0) }) {
                continue
            }

            let title = HTMLEntityDecoder.decode(meta.t ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let score = scoreImageCandidate(title: title, imageURL: normalizedURL, item: item, query: query)
            // 严格过滤明显跑题结果（防搜索引擎兜底返回无关内容）
            guard score >= 2 else { continue }

            let thumb = meta.turl?.trimmingCharacters(in: .whitespacesAndNewlines)
            let safeThumb = (thumb?.hasPrefix("https://") == true) ? thumb : nil
            results.append(ProductImageCandidate(
                title: title.isEmpty ? item.displayTitle : title,
                imageURL: normalizedURL,
                thumbnailURL: safeThumb,
                sourceLabel: "全网商品图",
                score: score
            ))
        }
        return deduplicateAndSort(results)
    }

    private static func searchMobileBingImages(
        query: String,
        item: GearItem,
        session: URLSession
    ) async -> [ProductImageCandidate] {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return []
        }

        // 同时兼容国内直连 (cn.bing.com) 与海外/代理 (www.bing.com)，使用移动端 Safari UA 避免触发桌面端反爬
        let hosts = ["cn.bing.com", "www.bing.com"]
        var all: [ProductImageCandidate] = []
        for host in hosts {
            guard let url = URL(string: "https://\(host)/images/async?q=\(encoded)&first=0&count=15&mmasync=1") else {
                continue
            }
            var req = URLRequest(url: url, timeoutInterval: 8)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            req.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
            guard let (data, resp) = try? await session.data(for: req),
                  let http = resp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                continue
            }
            let parsed = parseMobileBingImageHTML(html, item: item, query: query)
            all.append(contentsOf: parsed)
            if all.count >= 6 { break }
        }
        return deduplicateAndSort(all)
    }

    /// 评估候选图标题与当前装备品牌/型号/槽位的匹配度（有效筛除同系列但错品类的干扰图，例如搜裤子时筛掉羽绒服）
    private static func scoreImageCandidate(title: String, imageURL: String, item: GearItem, query: String) -> Int {
        let lowerTitle = title.lowercased()
        let lowerURL = imageURL.lowercased()
        var score = 0

        // 1. 品牌与中英文关键词命中
        let rawKeywords = ([item.brand, item.name, item.modelCode, query]
            .joined(separator: " ")
            .lowercased())
        let brandAliasMap: [(cn: String, en: String)] = [
            ("迪桑特", "descente"), ("始祖鸟", "arcteryx"), ("巴塔哥尼亚", "patagonia"),
            ("萨洛蒙", "salomon"), ("优衣库", "uniqlo"), ("耐克", "nike"),
            ("阿迪达斯", "adidas"), ("北面", "north face"), ("凯乐石", "kailas"),
            ("可隆", "kolon"), ("蒙贝尔", "montbell"), ("安踏", "anta"), ("李宁", "lining")
        ]
        var brandMatched = false
        for pair in brandAliasMap {
            if rawKeywords.contains(pair.cn) || rawKeywords.contains(pair.en) {
                if lowerTitle.contains(pair.cn) || lowerTitle.contains(pair.en) || lowerURL.contains(pair.en) {
                    score += 5
                    brandMatched = true
                }
            }
        }
        let cleanBrand = item.brand.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !brandMatched && cleanBrand.count >= 2 && (lowerTitle.contains(cleanBrand) || lowerURL.contains(cleanBrand)) {
            score += 5
        }

        // 2. 名称有效词（支持中文片段与英文/型号数字词）
        let tokens = rawKeywords
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 2 && !["men", "mens", "women", "womens", "the", "series", "系列", "男士", "女士", "同款"].contains($0) }
        var tokenHits = 0
        for token in Set(tokens) {
            if lowerTitle.contains(token) {
                tokenHits += 1
                score += 2
            }
        }

        // 中文双字词补充匹配（如 "加绒"、"冲锋"、"抓绒"、"羽绒"）
        let cnDescriptors = ["加绒", "长裤", "短裤", "运动裤", "冲锋裤", "工装裤", "牛仔裤", "羽绒", "冲锋衣", "软壳", "硬壳", "抓绒", "卫衣", "衬衫", "跑鞋", "越野鞋", "徒步鞋", "背包", "冷帽", "棒球帽", "围巾", "墨镜"]
        for word in cnDescriptors where rawKeywords.contains(word) && lowerTitle.contains(word) {
            score += 3
        }

        // 3. 品类一致加分 & 明显错品类降权
        let slotKeywords: [GearSlot: [String]] = [
            .bottom: ["裤", "pant", "trouser", "short", "jogger", "下装", "legging"],
            .footwear: ["鞋", "shoe", "boot", "sneaker", "runner", "xt-6", "gtx"],
            .shell: ["外套", "夹克", "冲锋衣", "羽绒服", "棉服", "大衣", "风衣", "jacket", "hoody", "hoodie", "parka", "coat", "shell"],
            .mid: ["抓绒", "毛衣", "卫衣", "针织", "fleece", "pullover", "sweater", "zip-neck", "中层", "内胆"],
            .base: ["t恤", "短袖", "打底", "衬衫", "tee", "shirt", "baselayer"],
            .bag: ["包", "pack", "bag", "tote", "sling"],
            .head: ["帽", "beanie", "cap", "toque", "hat"],
            .accessory: ["围巾", "墨镜", "眼镜", "手套", "腰带", "scarf", "sunglass", "glove"]
        ]
        if let ownWords = slotKeywords[item.slot], ownWords.contains(where: { lowerTitle.contains($0) }) {
            score += 4
        }
        // 若标题明显属于其它互斥大类（如搜下装裤子但标题写着羽绒服/鞋/背包），扣分避免排第一
        let mutuallyExclusive: [GearSlot: [String]] = [
            .bottom: ["羽绒服", "冲锋衣", "夹克", "跑鞋", "背包", "帽子", "down jacket"],
            .shell: ["运动裤", "长裤", "短裤", "跑鞋", "背包"],
            .footwear: ["羽绒服", "冲锋衣", "长裤", "短裤", "背包"],
            .bag: ["羽绒服", "长裤", "短裤", "跑鞋"]
        ]
        if let badWords = mutuallyExclusive[item.slot], badWords.contains(where: { lowerTitle.contains($0) }) {
            let hasOwn = slotKeywords[item.slot]?.contains(where: { lowerTitle.contains($0) }) ?? false
            if !hasOwn {
                score -= 5
            }
        }

        // 4. 可信电商/户外媒体图床轻微加分
        let trustedCDNs = ["zdmimg.com", "smzdm.com", "360buyimg.com", "alicdn.com", "shopify.com", "arcteryx.com", "patagonia.com", "descente", "uniqlo", "geilicdn.com"]
        if trustedCDNs.contains(where: { lowerURL.contains($0) }) {
            score += 2
        }

        // 若标题仅含泛词（如"商品详情"），仅在图片来自可信电商图床时给予保底分
        if title == "商品详情" && trustedCDNs.contains(where: { lowerURL.contains($0) }) {
            return max(score, 3)
        }
        return score
    }

    private static func deduplicateAndSort(_ list: [ProductImageCandidate]) -> [ProductImageCandidate] {
        var seen: Set<String> = []
        var unique: [ProductImageCandidate] = []
        for item in list.sorted(by: { $0.score > $1.score }) {
            if seen.insert(item.imageURL).inserted {
                unique.append(item)
            }
        }
        return unique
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

    private static func searchAuthorizedStoreImages(brand: String, name: String, session: URLSession) async -> [ProductImageCandidate] {
        let englishBrand = brand.components(separatedBy: " ").first(where: { $0.range(of: "[A-Za-z]", options: .regularExpression) != nil }) ?? ""
        let query = [englishBrand, name].filter { !$0.isEmpty }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty,
              let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return []
        }

        // 提取有效英文/数字关键词做严格标题匹配，防止拿到无关图片
        let tokens = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 2 && !["men", "mens", "women", "womens", "the", "jacket", "hoody", "hoodie", "pant", "shirt"].contains($0) }
        guard !tokens.isEmpty else { return [] }

        let stores = [
            "www.outsidersstore.com",
            "www.urbanindustry.co.uk",
            "www.evo.com",
            "kith.com",
            "sneakerpolitics.com",
            "www.suburban.com.hk"
        ]

        var results: [ProductImageCandidate] = []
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
                let rawTitle = product.title ?? ""
                let title = rawTitle.lowercased()
                let matchesAll = tokens.allSatisfy { title.contains($0) }
                guard matchesAll else { continue }
                if var img = product.image ?? product.featured_image?.url, !img.isEmpty {
                    if img.hasPrefix("//") { img = "https:" + img }
                    if img.hasPrefix("https://") {
                        results.append(ProductImageCandidate(
                            title: rawTitle,
                            imageURL: img,
                            sourceLabel: "户外授权店",
                            score: 12
                        ))
                    }
                }
            }
            if results.count >= 4 { break }
        }
        return results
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
