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

    func testSearchBuildsRequestAndMapsResponse() async throws {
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

    func testRejectsHTTPFailure() async {
        MockURLProtocol.handler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!, Data())
        }
        do {
            _ = try await AIGearSearchService.searchGear(query: "jacket", config: AIGearConfig(apiKey: "example"), session: session())
            XCTFail("Expected request failure")
        } catch AIGearSearchService.SearchError.requestFailed(let status) {
            XCTAssertEqual(status, 401)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testGeminiURLNormalizationAndFencedJSON() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions"
            )
            let content = """
            ```json
            {"name":"Gamma MX Hoody","brand":"Arc'teryx","fabricDetail":"Fortius 2.0","weightGrams":570,"warmth":68,"waterproof":52,"windproof":84,"minC":-2,"maxC":14}
            ```
            """
            let data = try JSONSerialization.data(withJSONObject: ["choices": [["message": ["role": "assistant", "content": content]]]])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }
        let config = AIGearConfig(baseURL: "https://generativelanguage.googleapis.com/v1beta", model: "gemini-2.5-flash", apiKey: "AIza-test")
        let item = try await AIGearSearchService.searchGear(query: "始祖鸟 gamma mx hoody", config: config, session: session())
        XCTAssertEqual(item.name, "Gamma MX Hoody")
        XCTAssertEqual(item.weightGrams, 570)
        XCTAssertEqual(item.tempRange.minC, -2)
        XCTAssertEqual(item.tempRange.maxC, 14)
    }
}