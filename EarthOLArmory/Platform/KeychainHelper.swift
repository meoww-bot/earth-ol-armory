import Foundation
import Security
import ArmoryCore

enum AISettingsStore {
    private static let service = "page.meow.EarthOLArmory.ai"
    private static let account = "apiKey"
    private static let baseURLKey = "ai.baseURL"
    private static let modelKey = "ai.model"

    static func load() -> AIGearConfig {
        let defaults = UserDefaults.standard
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let key = SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess
            ? (result as? Data).flatMap { String(data: $0, encoding: .utf8) } ?? ""
            : ""
        let fallback = AIGearConfig()
        return AIGearConfig(baseURL: defaults.string(forKey: baseURLKey) ?? fallback.baseURL,
                            model: defaults.string(forKey: modelKey) ?? fallback.model,
                            apiKey: key)
    }

    @discardableResult
    static func save(_ config: AIGearConfig) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status: OSStatus
        if config.apiKey.isEmpty {
            status = SecItemDelete(query as CFDictionary)
        } else {
            let data = Data(config.apiKey.utf8)
            let update = [kSecValueData as String: data]
            let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
            if updateStatus == errSecItemNotFound {
                var item = query
                item[kSecValueData as String] = data
                item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                status = SecItemAdd(item as CFDictionary, nil)
            } else {
                status = updateStatus
            }
        }
        guard status == errSecSuccess || (config.apiKey.isEmpty && status == errSecItemNotFound) else { return false }
        UserDefaults.standard.set(config.baseURL, forKey: baseURLKey)
        UserDefaults.standard.set(config.model, forKey: modelKey)
        return true
    }
}