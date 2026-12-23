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

    func testSearchBuildsRequestAndMapsResponse() async throws {
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer " + "example")
            let body = try XCTUnwrap(request.httpBody)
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
}