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
            let responseMimeType: String
            let temperature: Double
        }
        let systemInstruction: Content
        let contents: [Content]
        let generationConfig: GenerationConfig
    }

    private struct GeminiGenerateResponse: Decodable {
        struct Candidate: Decodable {
            struct Content: Decodable {
                struct Part: Decodable { let text: String? }
                let parts: [Part]?
            }
            let content: Content?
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
        Return only a JSON object describing the requested clothing or gear. Use keys name, brand, modelCode, fabricDetail, weightGrams, retailPriceCNY, warmth, waterproof, windproof, breathability, mobility, versatility, minC, maxC, summary. Scores are integers 0-100, temperatures are Celsius, and retailPriceCNY is an approximate CNY retail price. Use null for unknown values. Do not invent a weight. Write summary in concise Chinese.
        """

        let rawContent: String
        if config.isGeminiHost {
            rawContent = try await callGeminiNative(
                query: query,
                prompt: prompt,
                baseComponents: baseComponents,
                model: config.model,
                apiKey: config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                session: session
            )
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

        return try parseDraftJSON(rawContent, query: query)
    }

    private static func callGeminiNative(
        query: String,
        prompt: String,
        baseComponents: URLComponents,
        model: String,
        apiKey: String,
        session: URLSession
    ) async throws -> String {
        let modelID = stripModelsPrefix(model.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !modelID.isEmpty else { throw SearchError.invalidConfiguration }

        var comps = baseComponents
        comps.path = "/v1beta/models/\(modelID):generateContent"
        guard let url = comps.url else { throw SearchError.invalidConfiguration }

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let payload = GeminiGenerateRequest(
            systemInstruction: .init(role: nil, parts: [.init(text: prompt)]),
            contents: [.init(role: "user", parts: [.init(text: query)])],
            generationConfig: .init(responseMimeType: "application/json", temperature: 0.2)
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw SearchError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            throw SearchError.requestFailed(http.statusCode, extractErrorMessage(from: data))
        }

        let decoded = try JSONDecoder().decode(GeminiGenerateResponse.self, from: data)
        let text = decoded.candidates?.first?.content?.parts?.compactMap(\.text).joined(separator: "\n") ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SearchError.invalidResponse
        }
        return text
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
        let price = max(0, draft.retailPriceCNY ?? 0)
        return GearItem(
            name: draft.name,
            brand: draft.brand ?? "",
            modelCode: draft.modelCode ?? "",
            slot: inferred.slot,
            rarity: inferred.rarity,
            primaryColor: inferred.inferredColor ?? GearColor(name: "曜石黑", hex: "#1C1E22"),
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
            notes: draft.summary ?? ""
        )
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
