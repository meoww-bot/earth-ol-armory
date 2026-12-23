import Foundation
import StoreKit

/// StoreKit 2 会员管理（苹果原生端上 JWS 离线/在线验签，无需自建校验服务器）
@MainActor
final class SubscriptionManager: ObservableObject {
    static let monthlyProductID = "page.meow.EarthOLArmory.pro.monthly"
    static let lifetimeProductID = "page.meow.EarthOLArmory.pro.lifetime"
    static let allProductIDs = [monthlyProductID, lifetimeProductID]

    @Published private(set) var products: [Product] = []
    @Published private(set) var purchasedProductIDs: Set<String> = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var transactionListener: Task<Void, Never>?

    var isProUnlocked: Bool {
        !purchasedProductIDs.isEmpty
    }

    var activePlanLabel: String {
        if purchasedProductIDs.contains(Self.lifetimeProductID) {
            return "Pro 永久版"
        }
        if purchasedProductIDs.contains(Self.monthlyProductID) {
            return "Pro 订阅中"
        }
        return "免费版"
    }

    init() {
        transactionListener = listenForTransactions()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    deinit {
        transactionListener?.cancel()
    }

    func loadProducts() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: Self.allProductIDs)
            products = loaded.sorted { $0.price < $1.price }
        } catch {
            errorMessage = "读取 App Store 商品失败：\(error.localizedDescription)"
        }
    }

    func refreshEntitlements() async {
        var active: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if let transaction = checkVerified(result), transaction.revocationDate == nil {
                active.insert(transaction.productID)
            }
        }
        purchasedProductIDs = active
    }

    func purchase(_ product: Product) async -> Bool {
        errorMessage = nil
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard let transaction = checkVerified(verification) else {
                    errorMessage = "苹果交易签名校验未通过。"
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                return true
            case .userCancelled:
                return false
            case .pending:
                errorMessage = "订单正在等待批准（如家庭共享审批）。"
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = "购买失败：\(error.localizedDescription)"
            return false
        }
    }

    func restorePurchases() async {
        errorMessage = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !isProUnlocked {
                errorMessage = "未找到有效的 Pro 购买记录。"
            }
        } catch {
            errorMessage = "恢复购买失败：\(error.localizedDescription)"
        }
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                let verified = await MainActor.run { self.checkVerified(update) }
                if let transaction = verified {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) -> T? {
        switch result {
        case .verified(let safe):
            return safe
        case .unverified:
            return nil
        }
    }
}
