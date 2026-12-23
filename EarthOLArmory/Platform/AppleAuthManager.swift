import Foundation
import AuthenticationServices
import Security

/// Apple ID 匿名登录账户信息（仅保存本机 Keychain，无需自建用户表）
struct AppleAccount: Codable, Equatable {
    let userID: String
    let displayName: String
    let email: String?
    let signedInAt: Date

    /// 生成 RPG 风格的匿名展示名（如 "冒险者 #A3F9"）
    var anonymousHandle: String {
        if !displayName.isEmpty {
            return displayName
        }
        let suffix = String(userID.replacingOccurrences(of: ".", with: "").suffix(4)).uppercased()
        return "冒险者 #\(suffix.isEmpty ? "0001" : suffix)"
    }
}

/// Sign in with Apple（支持「隐藏邮件地址」匿名登录）
@MainActor
final class AppleAuthManager: ObservableObject {
    @Published private(set) var account: AppleAccount?
    @Published var authError: String?

    private static let service = "page.meow.EarthOLArmory.appleAuth"
    private static let accountKey = "appleAccount"

    init() {
        self.account = Self.loadFromKeychain()
    }

    var isSignedIn: Bool {
        account != nil
    }

    /// 处理原生 SignInWithAppleButton 回调
    func handleAuthorization(_ result: Result<ASAuthorization, Error>) {
        authError = nil
        switch result {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else {
                authError = "未能获取 Apple ID 凭证。"
                return
            }
            let existing = Self.loadFromKeychain()
            let formatter = PersonNameComponentsFormatter()
            let formattedName = credential.fullName.map { formatter.string(from: $0).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
            let finalName = !formattedName.isEmpty ? formattedName : (existing?.displayName ?? "")
            let finalEmail = credential.email ?? existing?.email

            let newAccount = AppleAccount(
                userID: credential.user,
                displayName: finalName,
                email: finalEmail,
                signedInAt: existing?.signedInAt ?? Date()
            )
            Self.saveToKeychain(newAccount)
            self.account = newAccount

        case .failure(let error):
            let nsErr = error as NSError
            if nsErr.domain == ASAuthorizationError.errorDomain,
               nsErr.code == ASAuthorizationError.canceled.rawValue {
                return
            }
            if nsErr.code == 1000 || nsErr.code == 1001 {
                authError = "Apple 登录需要正式 Apple 开发者证书启用 Sign in with Apple 权限（当前侧载/未签名环境暂不可用）。"
            } else {
                authError = "Apple 登录失败：\(error.localizedDescription)"
            }
        }
    }

    /// 校验当前 Apple ID 授权是否仍有效（用户在系统设置撤销授权时自动登出）
    func verifyCredentialState() async {
        guard let userID = account?.userID else { return }
        let provider = ASAuthorizationAppleIDProvider()
        do {
            let state = try await provider.credentialState(forUserID: userID)
            if state == .revoked || state == .notFound {
                signOut()
            }
        } catch {
            // 离线或无权限时保持本地状态
        }
    }

    func signOut() {
        Self.deleteFromKeychain()
        account = nil
        authError = nil
    }

    // MARK: - Keychain 读写

    private static func loadFromKeychain() -> AppleAccount? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(AppleAccount.self, from: data)
    }

    private static func saveToKeychain(_ account: AppleAccount) {
        guard let data = try? JSONEncoder().encode(account) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    private static func deleteFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey
        ]
        SecItemDelete(query as CFDictionary)
    }
}
