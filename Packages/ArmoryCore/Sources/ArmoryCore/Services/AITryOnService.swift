import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// AI 真实试穿立绘生成服务（调用 Gemini 图像生成接口，把身上真实装备穿到与身高/体重匹配的 3D 拟人角色身上）
public enum AITryOnService {
    public enum TryOnError: LocalizedError {
        case requiresGeminiKey
        case requestFailed(Int, String?)
        case noImageReturned

        public var errorDescription: String? {
            switch self {
            case .requiresGeminiKey:
                return "AI 试穿立绘需要配置 Gemini API Key（可在「统计 → AI 搜索设置」中填入）。"
            case .requestFailed(let code, let detail):
                if let detail, !detail.isEmpty {
                    return "AI 生成试穿图失败（HTTP \(code)）：\(detail)"
                }
                return "AI 生成试穿图失败（HTTP \(code)）。"
            case .noImageReturned:
                return "当前模型未返回图像数据，请确认 Gemini Key 具备图像生成权限。"
            }
        }
    }

    public struct ReferenceImage: Sendable {
        public let label: String
        public let jpegData: Data
        public init(label: String, jpegData: Data) {
            self.label = label
            self.jpegData = jpegData
        }
    }

    private struct GenerateImageRequest: Encodable {
        struct InlineData: Encodable {
            let mimeType: String
            let data: String
        }
        struct Part: Encodable {
            let text: String?
            let inlineData: InlineData?
        }
        struct Content: Encodable {
            let role: String
            let parts: [Part]
        }
        struct GenerationConfig: Encodable {
            let responseModalities: [String]
        }
        let contents: [Content]
        let generationConfig: GenerationConfig
    }

    private struct GenerateImageResponse: Decodable {
        struct Candidate: Decodable {
            struct Content: Decodable {
                struct Part: Decodable {
                    struct InlineData: Decodable {
                        let mimeType: String?
                        let data: String?
                    }
                    let inlineData: InlineData?
                }
                let parts: [Part]?
            }
            let content: Content?
        }
        let candidates: [Candidate]?
    }

    private struct ErrorEnvelope: Decodable {
        struct Inner: Decodable { let message: String? }
        let error: Inner?
    }

    /// 依次尝试 Gemini 图像生成模型，返回生成的试穿立绘 PNG/JPEG Data
    public static func generateTryOnImage(
        profile: CharacterProfile,
        equippedItems: [GearItem],
        referenceImages: [ReferenceImage] = [],
        config: AIGearConfig,
        session: URLSession = .shared
    ) async throws -> Data {
        let apiKey = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty, config.isGeminiHost else {
            throw TryOnError.requiresGeminiKey
        }

        let gearLines = equippedItems
            .sorted { $0.slot.sortOrder < $1.slot.sortOrder }
            .map { "- \($0.slot.displayName): \($0.displayTitle) in color \($0.primaryColor.name) (\($0.primaryColor.hex)), material: \($0.fabricDetail.isEmpty ? $0.material.displayName : $0.fabricDetail)" }
            .joined(separator: "\n")

        let prompt = """
        Generate a single clean, vertical 3:4 full-body studio character render for a dark RPG outdoor wardrobe iOS app.
        Subject: A realistically proportioned stylized 3D humanoid character (\(profile.promptDescription)), standing confidently head-to-toe in a neutral front 3/4 RPG loadout pose on a subtle glowing circular cyan-amber holographic turntable pedestal.
        Background: Clean deep dark navy-slate studio backdrop (#0B0E14) with subtle rim lighting and ZERO UI buttons, ZERO text, ZERO borders, ZERO watermarks.
        Outfit worn by the character (match the attached reference product photos and exact colors faithfully):
        \(gearLines.isEmpty ? "- Simple dark athletic base layer and sneakers" : gearLines)
        Ensure the full body from head to shoes is centered and completely visible with generous dark margin on left and right for overlay UI slots.
        """

        var parts: [GenerateImageRequest.Part] = [.init(text: prompt, inlineData: nil)]
        for ref in referenceImages.prefix(5) {
            parts.append(.init(text: "Reference photo for \(ref.label):", inlineData: nil))
            parts.append(.init(text: nil, inlineData: .init(mimeType: "image/jpeg", data: ref.jpegData.base64EncodedString())))
        }

        let payload = GenerateImageRequest(
            contents: [.init(role: "user", parts: parts)],
            generationConfig: .init(responseModalities: ["IMAGE", "TEXT"])
        )
        let bodyData = try JSONEncoder().encode(payload)

        // 按优先级尝试 Gemini 官方支持图像输出的模型
        let candidateModels = [
            "gemini-2.5-flash-image",
            "gemini-2.0-flash-exp-image-generation"
        ]

        var lastError: Error = TryOnError.noImageReturned
        for modelID in candidateModels {
            guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(modelID):generateContent") else {
                continue
            }
            var request = URLRequest(url: url, timeoutInterval: 75)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.httpBody = bodyData

            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else { continue }
                if !(200...299).contains(http.statusCode) {
                    let msg = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error?.message
                    lastError = TryOnError.requestFailed(http.statusCode, msg.map { String($0.prefix(140)) })
                    if http.statusCode == 404 || http.statusCode == 400 {
                        continue // 尝试下一个可用生图模型
                    }
                    throw lastError
                }

                let decoded = try JSONDecoder().decode(GenerateImageResponse.self, from: data)
                let allParts = decoded.candidates?.first?.content?.parts ?? []
                if let b64 = allParts.compactMap({ $0.inlineData?.data }).first,
                   let imgData = Data(base64Encoded: b64),
                   !imgData.isEmpty {
                    return imgData
                }
                lastError = TryOnError.noImageReturned
            } catch let err as TryOnError {
                lastError = err
                if case .requestFailed(let code, _) = err, code == 401 || code == 403 {
                    throw err
                }
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    /// 计算当前体型 + 装备组合的缓存键
    public static func cacheKey(profile: CharacterProfile, items: [GearItem]) -> String {
        let itemTokens = items
            .sorted { $0.slot.sortOrder < $1.slot.sortOrder }
            .map { "\($0.slot.rawValue):\($0.id.uuidString.prefix(8)):\($0.primaryColor.hex.dropFirst())" }
            .joined(separator: "_")
        let raw = "\(profile.cacheSignature)_\(itemTokens)"
        let safe = raw.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "", options: .regularExpression)
        return "tryon_\(safe.prefix(72)).jpg"
    }
}
