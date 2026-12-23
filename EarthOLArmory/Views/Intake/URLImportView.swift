import SwiftUI
import ArmoryCore

/// 官网链接导入页（支持 Arc'teryx / Patagonia / Shopify JSON-LD / OpenGraph 解析 + 防爬降级粘贴文本解析）
struct URLImportView: View {
    @ObservedObject var viewModel: AppViewModel
    var onComplete: () -> Void

    @State private var urlInput = ""
    @State private var pastedText = ""
    @State private var isParsing = false
    @State private var parsedDraft: ParsedProductDraft?
    @State private var errorMessage: String?
    @State private var showConfirmForm = false

    private let exampleLinks = [
        ("始祖鸟 Beta LT", "https://arcteryx.com/us/en/shop/mens/beta-lt-jacket"),
        ("巴塔 Torrentshell 3L", "https://www.patagonia.com/product/mens-torrentshell-3l-rain-jacket/85241.html"),
        ("萨洛蒙 XT-6 GTX", "https://www.salomon.com/en-us/shop/product/xt-6-gore-tex-lg9153.html")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("粘贴官网商品链接", systemImage: "link")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)

                    HStack(spacing: 8) {
                        TextField("https://arcteryx.com/...", text: $urlInput)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(10)
                            .background(RPGTheme.bgElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(RPGTheme.textPrimary)

                        Button {
                            Task { await parseURL() }
                        } label: {
                            Group {
                                if isParsing {
                                    ProgressView().tint(.black)
                                } else {
                                    Text("解析")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.black)
                                }
                            }
                            .frame(width: 62, height: 40)
                            .background(RPGTheme.accentGold)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .disabled(urlInput.trimmingCharacters(in: .whitespaces).isEmpty || isParsing)
                    }

                    Text("支持自动解析 JSON-LD、OpenGraph、价格、官方图、面料与颜色，并结合内置装备百科自动补全温区和六维属性。")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textMuted)

                    // 示例快捷填充
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(exampleLinks, id: \.0) { label, link in
                                Button {
                                    urlInput = link
                                } label: {
                                    Text(label)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(RPGTheme.accentCyan)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(RPGTheme.accentCyan.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .rpgCard()

                if let errorMessage {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("解析提示", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(errorMessage)
                            .font(.system(size: 11))
                    }
                    .foregroundStyle(RPGTheme.accentGold)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RPGTheme.accentGold.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                // 降级通道：直接粘贴商品标题/详情文本
                VStack(alignment: .leading, spacing: 8) {
                    Label("或者：粘贴网页商品文字（防爬站兜底）", systemImage: "doc.text.magnifyingglass")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    TextEditor(text: $pastedText)
                        .frame(minHeight: 88)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(RPGTheme.bgElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Button {
                        let draft = ProductURLParser.parsePastedText(pastedText, sourceURL: urlInput.isEmpty ? nil : urlInput)
                        parsedDraft = draft
                        errorMessage = nil
                    } label: {
                        Text("智能提取粘贴文本")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RPGTheme.bgElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .disabled(pastedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(14)
                .rpgCard()

                if let draft = parsedDraft {
                    previewCard(draft)
                }
            }
            .padding(16)
        }
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .sheet(isPresented: $showConfirmForm) {
            if let draft = parsedDraft {
                NavigationStack {
                    ManualGearFormView(viewModel: viewModel, editingItem: nil, draftItem: draft.suggestedItem) {
                        showConfirmForm = false
                        onComplete()
                    }
                }
            }
        }
    }

    private func previewCard(_ draft: ParsedProductDraft) -> some View {
        let item = draft.suggestedItem
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("解析成功")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.accentEmerald)
                Spacer()
                Text(draft.extractionSource)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(RPGTheme.textMuted)
            }

            HStack(spacing: 12) {
                GearThumbnailView(item: item, size: 68, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 4) {
                    RarityBadge(rarity: item.rarity)
                    Text(item.displayTitle)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    HStack(spacing: 8) {
                        Text(item.slot.displayName)
                        Text(item.tempRange.displayText)
                        if item.purchasePrice > 0 {
                            Text(ArmoryFormat.currency(item.purchasePrice, code: item.currency))
                                .foregroundStyle(RPGTheme.accentGold)
                        }
                    }
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(RPGTheme.textSecondary)
                }
            }

            if !draft.warnings.isEmpty {
                ForEach(draft.warnings, id: \.self) { warning in
                    Text("· \(warning)")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.accentGold)
                }
            }

            Button {
                showConfirmForm = true
            } label: {
                Label("确认属性并入库", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(RPGTheme.accentEmerald)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(14)
        .rpgCard(borderColor: RPGTheme.accentEmerald.opacity(0.45))
    }

    private func parseURL() async {
        isParsing = true
        errorMessage = nil
        parsedDraft = nil
        defer { isParsing = false }
        do {
            let draft = try await ProductURLParser.fetchAndParse(urlString: urlInput)
            var updatedDraft = draft
            // 若成功解析出远程图，顺手缓存一份到本地防止离线失效
            if let imgURL = draft.imageURL, let localName = await ImageStorage.downloadAndSave(from: imgURL) {
                updatedDraft.suggestedItem.imageFileName = localName
            }
            parsedDraft = updatedDraft
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
