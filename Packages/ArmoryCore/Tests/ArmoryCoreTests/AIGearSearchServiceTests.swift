import XCTest
@testable import ArmoryCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class AIGearSearchServiceTests: XCTestCase {
    private final class MockURLProtocol: URLProtocol {
        static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            do {
                let (response, data) = try Self.handler!(request)
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: data)
                client?.urlProtocolDidFinishLoading(self)
            } catch {
                client?.urlProtocol(self, didFailWithError: error)
            }
        }
        override func stopLoading() {}
    }

    private func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    private func readBody(from request: URLRequest) -> Data? {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else {
            return nil
        }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: bufferSize)
            if count > 0 {
                data.append(buffer, count: count)
            } else {
                break
            }
        }
        return data.isEmpty ? nil : data
    }

    func testOpenAICompatibleSearchBuildsRequestAndMapsResponse() async throws {
        MockURLProtocol.handler = { [self] request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer " + "example")
            let body = try XCTUnwrap(readBody(from: request))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(json["model"] as? String, "model")
            let content = #"{"name":"Test Jacket","brand":"Test","fabricDetail":"GORE-TEX","weightGrams":350,"waterproof":120,"minC":3,"maxC":18}"#
            let data = try JSONSerialization.data(withJSONObject: ["choices": [["message": ["role": "assistant", "content": content]]]])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }
        let config = AIGearConfig(baseURL: "https://example.com/v1/", model: "model", apiKey: "example")
        let item = try await AIGearSearchService.searchGear(query: "Test Jacket", config: config, session: session())
        XCTAssertEqual(item.name, "Test Jacket")
        XCTAssertEqual(item.brand, "Test")
        XCTAssertEqual(item.weightGrams, 350)
        XCTAssertEqual(item.stats.waterproof, 100)
        XCTAssertEqual(item.tempRange.minC, 3)
        XCTAssertEqual(item.material, .goreTex)
    }

    func testGeminiNativeGenerateContentStripsModelsPrefix() async throws {
        MockURLProtocol.handler = { [self] request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"
            )
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), "AIza-test")
            let body = try XCTUnwrap(readBody(from: request))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertNotNil(json["contents"])
            let content = ##"{"name":"Gamma MX Hoody","brand":"Arc'teryx","fabricDetail":"Fortius 2.0","weightGrams":570,"retailPriceCNY":3800,"warmth":68,"waterproof":52,"windproof":84,"minC":-2,"maxC":14,"primaryColorName":"Forage 军绿","primaryColorHex":"#4B5644","availableColors":[{"name":"Black 曜石黑","hex":"#1C1E22"},{"name":"Forage 军绿","hex":"#4B5644"}],"officialURL":"https://arcteryx.com/us/en/shop/mens/gamma-mx-hoody","summary":"秋冬保暖软壳"}"##
            let responseObj: [String: Any] = [
                "candidates": [
                    ["content": ["parts": [["text": content]]]]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: responseObj)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }
        let config = AIGearConfig(
            baseURL: "https://generativelanguage.googleapis.com/v1beta/openai",
            model: "models/gemini-2.5-flash",
            apiKey: "AIza-test"
        )
        let item = try await AIGearSearchService.searchGear(query: "始祖鸟 gamma mx hoody", config: config, session: session())
        XCTAssertEqual(item.name, "Gamma MX Hoody")
        XCTAssertEqual(item.weightGrams, 570)
        XCTAssertEqual(item.purchasePrice, 3800)
        XCTAssertEqual(item.tempRange.minC, -2)
        XCTAssertEqual(item.tempRange.maxC, 14)
        XCTAssertEqual(item.primaryColor.name, "Forage 军绿")
        XCTAssertEqual(item.primaryColor.hex, "#4B5644")
        XCTAssertEqual(item.officialColors?.count, 2)
        XCTAssertEqual(item.sourceURL, "https://arcteryx.com/us/en/shop/mens/gamma-mx-hoody")
        XCTAssertEqual(item.notes, "秋冬保暖软壳")
    }

    func testFetchGeminiModelsParsesAttributesAndFiltersMethods() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertTrue(request.url?.absoluteString.hasPrefix("https://generativelanguage.googleapis.com/v1beta/models") == true)
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), "AIza-test")
            let json = """
            {
              "models": [
                {
                  "name": "models/gemini-2.5-pro",
                  "version": "2.5",
                  "displayName": "Gemini 2.5 Pro",
                  "description": "Stable release of Gemini 2.5 Pro",
                  "inputTokenLimit": 1048576,
                  "outputTokenLimit": 65536,
                  "supportedGenerationMethods": ["generateContent", "countTokens"],
                  "temperature": 1,
                  "topP": 0.95,
                  "topK": 64,
                  "maxTemperature": 2,
                  "thinking": true
                },
                {
                  "name": "models/text-embedding-004",
                  "displayName": "Embedding",
                  "supportedGenerationMethods": ["embedContent"]
                }
              ]
            }
            """
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(json.utf8))
        }
        let config = AIGearConfig(baseURL: "https://generativelanguage.googleapis.com/v1beta", model: "", apiKey: "AIza-test")
        let models = try await AIGearSearchService.fetchModels(config: config, session: session())
        XCTAssertEqual(models.count, 1)
        XCTAssertEqual(models[0].id, "gemini-2.5-pro")
        XCTAssertEqual(models[0].displayName, "Gemini 2.5 Pro")
        XCTAssertEqual(models[0].inputTokenLimit, 1_048_576)
        XCTAssertEqual(models[0].outputTokenLimit, 65_536)
        XCTAssertEqual(models[0].thinking, true)
        XCTAssertEqual(models[0].topK, 64)
    }

    func testRejectsInsecureURL() async {
        let config = AIGearConfig(baseURL: "http://example.com", model: "model", apiKey: "example")
        do {
            _ = try await AIGearSearchService.searchGear(query: "jacket", config: config, session: session())
            XCTFail("Expected invalid configuration")
        } catch AIGearSearchService.SearchError.invalidConfiguration {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRejectsHTTPFailureWithDetail() async {
        MockURLProtocol.handler = { request in
            let body = Data(#"{"error":{"message":"API key not valid."}}"#.utf8)
            return (HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!, body)
        }
        do {
            _ = try await AIGearSearchService.searchGear(query: "jacket", config: AIGearConfig(apiKey: "example"), session: session())
            XCTFail("Expected request failure")
        } catch AIGearSearchService.SearchError.requestFailed(let status, let detail) {
            XCTAssertEqual(status, 401)
            XCTAssertEqual(detail, "API key not valid.")
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testBuildProductImageQueryAndMobileBingRanking() {
        let pants = GearItem(
            name: "Training 加绒裤",
            brand: "迪桑特",
            slot: .bottom,
            primaryColor: GearColor(name: "曜石黑", hex: "#1C1E22")
        )
        let q = AIGearSearchService.buildProductImageQuery(for: pants)
        XCTAssertTrue(q.contains("迪桑特"))
        XCTAssertTrue(q.contains("Training 加绒裤"))

        let sampleHTML = ##"""
        <a m="{&quot;t&quot;:&quot;DESCENTE迪桑特TRAINING系列羽绒服解析&quot;,&quot;murl&quot;:&quot;https://am.zdmimg.com/jacket.jpg&quot;,&quot;turl&quot;:&quot;https://ts1.mm.bing.net/th?id=jacket&quot;}"></a>
        <a m="{&quot;t&quot;:&quot;DESCENTE 迪桑特 TRAINING系列 男士加绒运动长裤 DTM2600PB&quot;,&quot;murl&quot;:&quot;https://qny.smzdm.com/pants.jpg&quot;,&quot;turl&quot;:&quot;https://ts2.mm.bing.net/th?id=pants&quot;}"></a>
        <a m="{&quot;t&quot;:&quot;风景素材模板&quot;,&quot;murl&quot;:&quot;https://img.shetu66.com/spam.jpg&quot;,&quot;turl&quot;:&quot;https://ts3.mm.bing.net/th?id=spam&quot;}"></a>
        """##
        let candidates = AIGearSearchService.parseMobileBingImageHTML(sampleHTML, item: pants, query: q)
        XCTAssertEqual(candidates.first?.imageURL, "https://qny.smzdm.com/pants.jpg")
        XCTAssertEqual(candidates.first?.thumbnailURL, "https://ts2.mm.bing.net/th?id=pants")
        XCTAssertFalse(candidates.contains { $0.imageURL.contains("shetu66") })
    }

    func testSearchGearWithGroundingsRetainsRedirectURLs() async throws {
        MockURLProtocol.handler = { request in
            let content = ##"{"name":"Training 加绒裤","brand":"迪桑特","fabricDetail":"涤纶抓绒","retailPriceCNY":1190,"warmth":72,"minC":-2,"maxC":12,"summary":"保暖训练长裤"}"##
            let responseObj: [String: Any] = [
                "candidates": [
                    [
                        "content": ["parts": [["text": content]]],
                        "groundingMetadata": [
                            "groundingChunks": [
                                ["web": ["uri": "https://vertexaisearch.cloud.google.com/grounding-api-redirect/abc123", "title": "迪桑特官方"]]
                            ]
                        ]
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: responseObj)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }
        let config = AIGearConfig(
            baseURL: "https://generativelanguage.googleapis.com/v1beta",
            model: "gemini-2.5-flash",
            apiKey: "AIza-test"
        )
        let result = try await AIGearSearchService.searchGearWithGroundings(query: "迪桑特 training 加绒裤", config: config, session: session())
        XCTAssertEqual(result.item.name, "Training 加绒裤")
        XCTAssertEqual(result.item.slot, .bottom)
        XCTAssertEqual(result.groundedURLs, ["https://vertexaisearch.cloud.google.com/grounding-api-redirect/abc123"])
    }
}
