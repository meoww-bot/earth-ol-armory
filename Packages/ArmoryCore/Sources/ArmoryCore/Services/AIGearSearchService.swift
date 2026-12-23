import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct AIGearConfig: Sendable {
    public var baseURL: String
    public var model: String
    public var apiKey: String

    public init(baseURL: String = "https://generativelanguage.googleapis.com/v1beta/openai", model: String = "gemini-2.5-flash", apiKey: String = "") {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
    }

    public var isConfigured: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public static let presets: [(label: String, baseURL: String, model: String)] = [
        ("Gemini 2.5 Flash", "https://generativelanguage.googleapis.com/v1beta/openai", "gemini-2.5-flash"),
        ("Gemini 2.5 Pro", "https://generativelanguage.googleapis.com/v1beta/openai", "gemini-2.5-pro"),
        ("DeepSeek", "https://api.deepseek.com/v1", "deepseek-chat"),
        ("通义千问", "https://dashscope.aliyuncs.com/compatible-mode/v1", "qwen-plus"),
        ("OpenAI", "https://api.openai.com/v1", "gpt-4o-mini")
    ]
}

public enum AIGearSearchService {
    public enum SearchError: LocalizedError {
        case invalidConfiguration, invalidResponse, requestFailed(Int)

        public var errorDescription: String? {
            switch self {
            case .invalidConfiguration: return "请配置有效的 HTTPS 接口、模型和 API Key。"
            case .invalidResponse: return "AI 返回的数据无法解析，请重试。"
            case .requestFailed(let status): return "AI 请求失败（HTTP \(status)）。"
            }
        }
    }

    private struct Message: Codable {
        let role: String
        let content: String
    }

    private struct Request: Encodable {
        let model: String
        let messages: [Message]
    }

    private struct Response: Decodable {
        struct Choice: Decodable { let message: Message }
        let choices: [Choice]
    }

    private struct Draft: Decodable {
        let name: String
        let brand: String?
        let modelCode: String?
        let fabricDetail: String?
        let weightGrams: Int?
        let warmth: Int?
        let waterproof: Int?
        let windproof: Int?
        let breathability: Int?
        let mobility: Int?
        let versatility: Int?
        let minC: Double?
        let maxC: Double?
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    public static func searchGear(query: String, config: AIGearConfig, session: URLSession = .shared) async throws -> GearItem {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard config.isConfigured, !query.isEmpty,
              var components = URLComponents(string: config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "https", components.host != nil,
              components.user == nil, components.password == nil, components.query == nil, components.fragment == nil else {
            throw SearchError.invalidConfiguration
        }
        let host = (components.host ?? "").lowercased()
        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("chat/completions") {
            components.path = "/" + path
        } else if host == "generativelanguage.googleapis.com" && !path.contains("openai") {
            components.path = "/v1beta/openai/chat/completions"
        } else {
            components.path = "/" + (path.isEmpty ? "" : path + "/") + "chat/completions"
        }
        guard let url = components.url else { throw SearchError.invalidConfiguration }

        var request = URLRequest(url: url, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "Authorization")
        let prompt = """
        Return only a JSON object describing the requested clothing or gear. Use keys name, brand, modelCode, fabricDetail, weightGrams, warmth, waterproof, windproof, breathability, mobility, versatility, minC, maxC. Scores are integers 0-100 and temperatures are Celsius. Use null for unknown values. Do not invent a weight.
        """
        request.httpBody = try JSONEncoder().encode(Request(model: config.model.trimmingCharacters(in: .whitespacesAndNewlines), messages: [
            Message(role: "system", content: prompt),
            Message(role: "user", content: query)
        ]))
        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw SearchError.invalidResponse }
        guard (200...299).contains(http.statusCode) else { throw SearchError.requestFailed(http.statusCode) }
        guard let content = try JSONDecoder().decode(Response.self, from: data).choices.first?.message.content else {
            throw SearchError.invalidResponse
        }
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
        let inferred = AttributeInferrer.infer(from: [query, draft.name, draft.brand ?? "", draft.fabricDetail ?? ""].joined(separator: " "))
        return GearItem(
            name: draft.name, brand: draft.brand ?? "", modelCode: draft.modelCode ?? "",
            slot: inferred.slot, rarity: inferred.rarity,
            primaryColor: inferred.inferredColor ?? GearColor(name: "曜石黑", hex: "#1C1E22"),
            stats: GearStats(warmth: draft.warmth ?? inferred.stats.warmth, waterproof: draft.waterproof ?? inferred.stats.waterproof,
                             windproof: draft.windproof ?? inferred.stats.windproof, breathability: draft.breathability ?? inferred.stats.breathability,
                             mobility: draft.mobility ?? inferred.stats.mobility, versatility: draft.versatility ?? inferred.stats.versatility),
            tempRange: TempRange(minC: draft.minC ?? inferred.tempRange.minC, maxC: draft.maxC ?? inferred.tempRange.maxC),
            material: inferred.material, fabricDetail: draft.fabricDetail ?? "",
            weightGrams: draft.weightGrams.flatMap { $0 > 0 ? $0 : nil },
            perks: inferred.perks, styles: inferred.styles, scenes: inferred.scenes, seasons: inferred.seasons
        )
    }
}