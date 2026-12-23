import SwiftUI
import AuthenticationServices

/// 账户（Apple ID 匿名登录）+ 付费 Pro + iCloud 云同步卡片
struct AccountSyncCard: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var authManager: AppleAuthManager
    @ObservedObject var subscription: SubscriptionManager
    @ObservedObject var syncManager: iCloudSyncManager

    @State private var showPaywall = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("账户与 iCloud 云同步", systemImage: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
                Button {
                    showPaywall = true
                } label: {
                    Text(subscription.activePlanLabel)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(subscription.isProUnlocked ? .black : RPGTheme.accentGold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(subscription.isProUnlocked ? RPGTheme.accentEmerald : RPGTheme.accentGold.opacity(0.16))
                        .clipShape(Capsule())
                }
            }

            // 1. Apple ID 匿名登录区
            if let account = authManager.account {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(RPGTheme.accentGold.opacity(0.18))
                            .frame(width: 42, height: 42)
                        Image(systemName: "apple.logo")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentGold)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.anonymousHandle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(RPGTheme.textPrimary)
                        Text(account.email ?? "Apple ID 匿名登录（已隐藏邮箱）")
                            .font(.system(size: 11))
                            .foregroundStyle(RPGTheme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button("退出") {
                        authManager.signOut()
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(RPGTheme.textMuted)
                }
                .padding(10)
                .background(RPGTheme.bgElevated)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("使用 Apple ID 一键匿名登录（可隐藏真实邮箱，不收集密码）")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textSecondary)
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { result in
                        authManager.handleAuthorization(result)
                    }
                    .signInWithAppleButtonStyle(.white)
                    .frame(height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            if let authErr = authManager.authError {
                Text(authErr)
                    .font(.system(size: 11))
                    .foregroundStyle(RPGTheme.accentGold)
            }

            Divider().background(RPGTheme.borderSubtle)

            // 2. iCloud 同步（Pro 专属）
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Image(systemName: "icloud.fill")
                                .foregroundStyle(RPGTheme.accentCyan)
                            Text("iCloud 多端同步")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(RPGTheme.textPrimary)
                            Text("PRO")
                                .font(.system(size: 9, weight: .black))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(RPGTheme.accentGold)
                                .foregroundStyle(.black)
                                .clipShape(Capsule())
                        }
                        Text(syncManager.state.label)
                            .font(.system(size: 11))
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { subscription.isProUnlocked && syncManager.isSyncEnabled },
                        set: { newValue in
                            if newValue && !subscription.isProUnlocked {
                                showPaywall = true
                            } else {
                                syncManager.isSyncEnabled = newValue
                                if newValue {
                                    Task { await viewModel.triggerICloudSync() }
                                }
                            }
                        }
                    ))
                    .labelsHidden()
                    .tint(RPGTheme.accentCyan)
                }

                HStack(spacing: 8) {
                    if subscription.isProUnlocked {
                        Button {
                            Task { await viewModel.triggerICloudSync() }
                        } label: {
                            Label("立即与 iCloud 同步", systemImage: "arrow.triangle.2.circlepath.icloud.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(RPGTheme.accentCyan)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            Label("升级 Pro 解锁 iCloud 自动同步", systemImage: "crown.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(RPGTheme.accentGold)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                }
            }
        }
        .padding(14)
        .rpgCard(borderColor: RPGTheme.accentCyan.opacity(0.28))
        .sheet(isPresented: $showPaywall) {
            ProPaywallSheet(subscription: subscription)
        }
        .task {
            await authManager.verifyCredentialState()
        }
    }
}
