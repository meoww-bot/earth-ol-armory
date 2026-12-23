import SwiftUI
import StoreKit

/// Pro 会员付费墙（解锁 iCloud 多端同步，基于 StoreKit 2 端上验签，无需自建校验服务器）
struct ProPaywallSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var subscription: SubscriptionManager
    @State private var purchasingID: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    heroHeader
                    benefitsCard
                    plansSection
                    footerActions
                }
                .padding(18)
            }
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("解锁地球OL Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                if subscription.products.isEmpty {
                    await subscription.loadProducts()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var heroHeader: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(RPGTheme.accentGold.opacity(0.18))
                    .frame(width: 76, height: 76)
                Image(systemName: "icloud.and.arrow.up.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(RPGTheme.accentGold)
            }
            Text("地球 Online · 装备库 Pro")
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(RPGTheme.textPrimary)
            Text("让你的装备档案与高清实拍图在多台 Apple 设备间自动同步，换机不丢数据。")
                .font(.system(size: 13))
                .foregroundStyle(RPGTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 6)
    }

    private var benefitsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            benefitRow(icon: "icloud.fill", title: "iCloud 云端双向同步", detail: "装备属性、耐久记录、收藏套装与实拍照片自动同步至你的专属 iCloud 云盘。", color: RPGTheme.accentCyan)
            benefitRow(icon: "lock.shield.fill", title: "零第三方服务器 · 纯苹果生态", detail: "数据仅存于你的个人 iCloud 空间，通过 StoreKit 2 端上校验权益，隐私完全归你。", color: RPGTheme.accentEmerald)
            benefitRow(icon: "iphone.and.arrow.forward", title: "换机与重装一键恢复", detail: "新设备登录同一 Apple ID 后自动拉回整个装备库。", color: RPGTheme.accentGold)
        }
        .padding(16)
        .rpgCard()
    }

    private func benefitRow(icon: String, title: String, detail: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 32, height: 32)
                .background(color.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var plansSection: some View {
        if subscription.isProUnlocked {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(RPGTheme.accentEmerald)
                VStack(alignment: .leading, spacing: 2) {
                    Text("已解锁：\(subscription.activePlanLabel)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("你现在可以开启并随时使用 iCloud 云同步。")
                        .font(.caption)
                        .foregroundStyle(RPGTheme.textSecondary)
                }
                Spacer()
            }
            .padding(14)
            .rpgCard(borderColor: RPGTheme.accentEmerald.opacity(0.5))
        } else if !subscription.products.isEmpty {
            VStack(spacing: 10) {
                ForEach(subscription.products, id: \.id) { product in
                    let isLifetime = product.id == SubscriptionManager.lifetimeProductID
                    Button {
                        Task {
                            purchasingID = product.id
                            let ok = await subscription.purchase(product)
                            purchasingID = nil
                            if ok { dismiss() }
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(product.displayName)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(isLifetime ? .black : RPGTheme.textPrimary)
                                    if isLifetime {
                                        Text("推荐")
                                            .font(.system(size: 10, weight: .black))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(.black.opacity(0.2))
                                            .foregroundStyle(.black)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(product.description)
                                    .font(.system(size: 11))
                                    .foregroundStyle(isLifetime ? .black.opacity(0.75) : RPGTheme.textSecondary)
                            }
                            Spacer()
                            if purchasingID == product.id {
                                ProgressView().tint(isLifetime ? .black : RPGTheme.accentGold)
                            } else {
                                Text(product.displayPrice)
                                    .font(.system(size: 16, weight: .heavy).monospacedDigit())
                                    .foregroundStyle(isLifetime ? .black : RPGTheme.accentGold)
                            }
                        }
                        .padding(14)
                        .background(isLifetime ? RPGTheme.accentGold : RPGTheme.bgCard)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isLifetime ? RPGTheme.accentGold : RPGTheme.borderSubtle, lineWidth: 1)
                        )
                    }
                    .disabled(purchasingID != nil)
                }
            }
        } else {
            VStack(spacing: 8) {
                if subscription.isLoading {
                    ProgressView().tint(RPGTheme.accentGold)
                    Text("正在连接 App Store...")
                        .font(.caption)
                        .foregroundStyle(RPGTheme.textMuted)
                } else {
                    Label("App Store 商品尚未上架/配置", systemImage: "info.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(RPGTheme.accentGold)
                    Text("在 App Store Connect 创建商品 ID（\(SubscriptionManager.monthlyProductID) / \(SubscriptionManager.lifetimeProductID)）或使用 Xcode Products.storekit 本地测试配置后，此处将自动显示价格与购买按钮。")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .rpgCard(borderColor: RPGTheme.accentGold.opacity(0.35))
        }

        if let err = subscription.errorMessage {
            Text(err)
                .font(.system(size: 12))
                .foregroundStyle(RPGTheme.accentDanger)
                .multilineTextAlignment(.center)
        }
    }

    private var footerActions: some View {
        VStack(spacing: 8) {
            Button("恢复已购买项目") {
                Task { await subscription.restorePurchases() }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(RPGTheme.accentCyan)

            Text("订阅通过你的 Apple ID 扣款，可在系统「设置 → Apple ID → 订阅」中随时管理或取消。")
                .font(.system(size: 10))
                .foregroundStyle(RPGTheme.textMuted)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }
}
