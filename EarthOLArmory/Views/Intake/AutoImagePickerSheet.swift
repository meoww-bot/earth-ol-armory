import SwiftUI
import UIKit
import ArmoryCore

/// 自动获取装备商品图选择器（支持实时搜索、微调关键词与一键高清下载回填）
struct AutoImagePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: GearItem
    var onPickImage: (UIImage, String) -> Void

    @State private var queryText: String
    @State private var candidates: [ProductImageCandidate] = []
    @State private var isSearching = false
    @State private var downloadingID: String?
    @State private var errorMessage: String?
    @State private var didAutoSearch = false

    init(item: GearItem, onPickImage: @escaping (UIImage, String) -> Void) {
        self.item = item
        self.onPickImage = onPickImage
        _queryText = State(initialValue: AIGearSearchService.buildProductImageQuery(for: item))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                contentArea
            }
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("自动获取装备图片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                guard !didAutoSearch else { return }
                didAutoSearch = true
                await performSearch()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var searchBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(RPGTheme.textMuted)
                TextField("品牌 + 型号 + 颜色（可手动微调）", text: $queryText)
                    .foregroundStyle(RPGTheme.textPrimary)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await performSearch() }
                    }
                if !queryText.isEmpty {
                    Button {
                        queryText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                }
                Button {
                    Task { await performSearch() }
                } label: {
                    Text("搜图")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RPGTheme.accentGold)
                        .clipShape(Capsule())
                }
                .disabled(isSearching || queryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RPGTheme.bgElevated)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            if !item.primaryColor.name.isEmpty {
                HStack(spacing: 6) {
                    Text("快捷加词：")
                        .font(.system(size: 10))
                        .foregroundStyle(RPGTheme.textMuted)
                    Button("+ \(item.primaryColor.name)") {
                        appendKeyword(item.primaryColor.name)
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(RPGTheme.accentCyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(RPGTheme.accentCyan.opacity(0.14))
                    .clipShape(Capsule())

                    Button("+ 官网图") {
                        appendKeyword("官网")
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(RPGTheme.accentGold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(RPGTheme.accentGold.opacity(0.14))
                    .clipShape(Capsule())

                    Spacer()
                }
            }
        }
        .padding(14)
        .background(RPGTheme.bgCard)
    }

    @ViewBuilder
    private var contentArea: some View {
        if isSearching {
            VStack(spacing: 12) {
                Spacer()
                ProgressView()
                    .scaleEffect(1.15)
                    .tint(RPGTheme.accentGold)
                Text("正在全网匹配商品图片…")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(RPGTheme.textSecondary)
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else if candidates.isEmpty {
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 38))
                    .foregroundStyle(RPGTheme.textMuted)
                Text(errorMessage ?? "暂未找到高相关度的商品图")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Text("可以尝试精简型号关键词（例如只留「品牌 + 核心系列 + 品类」）后重新搜图。")
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Button {
                    Task { await performSearch() }
                } label: {
                    Label("重试搜图", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(RPGTheme.accentGold)
                        .clipShape(Capsule())
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentDanger)
                            .padding(.horizontal, 4)
                    }

                    Text("找到 \(candidates.count) 张候选商品图，点击即可下载应用：")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .padding(.horizontal, 4)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ForEach(candidates) { candidate in
                            candidateCard(candidate)
                        }
                    }
                }
                .padding(14)
            }
        }
    }

    private func candidateCard(_ candidate: ProductImageCandidate) -> some View {
        let previewURL = URL(string: candidate.thumbnailURL ?? candidate.imageURL)
        let isDownloading = downloadingID == candidate.id

        return Button {
            Task { await selectCandidate(candidate) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Color(hex: "#19202E")
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if let previewURL {
                                AsyncImage(url: previewURL) { phase in
                                    switch phase {
                                    case .success(let img):
                                        img
                                            .resizable()
                                            .scaledToFill()
                                    case .failure:
                                        if let alt = URL(string: candidate.imageURL), alt != previewURL {
                                            AsyncImage(url: alt) { altPhase in
                                                if case .success(let img2) = altPhase {
                                                    img2.resizable().scaledToFill()
                                                } else {
                                                    Image(systemName: "photo")
                                                        .foregroundStyle(RPGTheme.textMuted)
                                                }
                                            }
                                        } else {
                                            Image(systemName: "photo")
                                                .foregroundStyle(RPGTheme.textMuted)
                                        }
                                    default:
                                        ProgressView().tint(RPGTheme.accentCyan)
                                    }
                                }
                            }
                        }
                        .clipped()

                    Text(candidate.sourceLabel)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.66))
                        .clipShape(Capsule())
                        .padding(6)

                    if isDownloading {
                        ZStack {
                            Color.black.opacity(0.6)
                            ProgressView()
                                .tint(RPGTheme.accentGold)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Text(candidate.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(RPGTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(height: 30, alignment: .topLeading)
            }
            .padding(8)
            .rpgCard(borderColor: isDownloading ? RPGTheme.accentGold : RPGTheme.borderSubtle)
        }
        .buttonStyle(.plain)
        .disabled(downloadingID != nil)
    }

    private func appendKeyword(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !queryText.localizedCaseInsensitiveContains(trimmed) else { return }
        queryText = queryText.trimmingCharacters(in: .whitespacesAndNewlines) + " " + trimmed
        Task { await performSearch() }
    }

    private func performSearch() async {
        let q = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }
        let hits = await AIGearSearchService.searchCandidateImages(for: item, customQuery: q)
        candidates = hits
        if hits.isEmpty {
            errorMessage = "未找到「\(q)」的商品图"
        }
    }

    private func selectCandidate(_ candidate: ProductImageCandidate) async {
        downloadingID = candidate.id
        errorMessage = nil
        defer { downloadingID = nil }
        if let image = await ImageStorage.downloadImage(from: candidate.imageURL, fallbackURL: candidate.thumbnailURL) {
            onPickImage(image, candidate.imageURL)
            dismiss()
        } else {
            errorMessage = "该图片源限制了下载，请点选另一张候选图。"
        }
    }
}
