import SwiftUI
import ArmoryCore

/// 名称资料搜索（优先支持 AI 自动检索任意型号 + 内置装备百科速查 + 离线关键词估算）
struct CatalogSearchView: View {
    @ObservedObject var viewModel: AppViewModel
    var onComplete: () -> Void

    @State private var query = ""
    @State private var filterSlot: GearSlot? = nil
    @State private var draftToConfirm: GearItem?

    // AI 搜索状态
    @State private var aiConfig: AIGearConfig = AISettingsStore.load()
    @State private var isAISearching = false
    @State private var aiError: String?
    @State private var showAISettings = false

    var results: [GearCatalogEntry] {
        GearCatalogService.search(query: query, slot: filterSlot)
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            searchHeader

            List {
                // AI 智能检索主入口（输入任意型号都能调用）
                Section {
                    aiSearchBanner
                        .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                if let aiError {
                    Section {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(RPGTheme.accentGold)
                            Text(aiError)
                                .font(.system(size: 12))
                                .foregroundStyle(RPGTheme.textSecondary)
                        }
                        .listRowBackground(RPGTheme.accentGold.opacity(0.10))
                    }
                }

                if !results.isEmpty {
                    Section(trimmedQuery.isEmpty ? "本地百科速查 (\(results.count))" : "本地百科匹配 (\(results.count))") {
                        ForEach(results) { entry in
                            Button {
                                Task { await openDraftWithImage(entry.toGearItem()) }
                            } label: {
                                catalogRow(entry)
                            }
                            .listRowBackground(RPGTheme.bgCard)
                        }
                    }
                } else if !trimmedQuery.isEmpty {
                    Section("离线兜底") {
                        Button {
                            let inferred = AttributeInferrer.infer(from: trimmedQuery)
                            draftToConfirm = GearItem(
                                name: trimmedQuery,
                                slot: inferred.slot,
                                rarity: inferred.rarity,
                                primaryColor: inferred.inferredColor ?? GearColor(name: "曜石黑", hex: "#1C1E22"),
                                stats: inferred.stats,
                                tempRange: inferred.tempRange,
                                material: inferred.material,
                                perks: inferred.perks,
                                styles: inferred.styles,
                                scenes: inferred.scenes,
                                seasons: inferred.seasons
                            )
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "wand.and.stars")
                                    .foregroundStyle(RPGTheme.accentCyan)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("离线关键词估算「\(trimmedQuery)」")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(RPGTheme.textPrimary)
                                    Text("不消耗 API，基于面料/品牌关键词快速生成草稿")
                                        .font(.system(size: 11))
                                        .foregroundStyle(RPGTheme.textMuted)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(RPGTheme.textMuted)
                            }
                        }
                        .listRowBackground(RPGTheme.bgCard)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .sheet(item: $draftToConfirm) { draft in
            NavigationStack {
                ManualGearFormView(viewModel: viewModel, editingItem: nil, draftItem: draft) {
                    draftToConfirm = nil
                    onComplete()
                }
            }
        }
        .sheet(isPresented: $showAISettings) {
            AISettingsSheet { updated in
                self.aiConfig = updated
                self.aiError = nil
            }
        }
        .onAppear {
            aiConfig = AISettingsStore.load()
        }
    }

    private var searchHeader: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(RPGTheme.textMuted)
                TextField("输入任意品牌型号（如 始祖鸟 gamma mx hoody）", text: $query)
                    .foregroundStyle(RPGTheme.textPrimary)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit {
                        if !trimmedQuery.isEmpty && results.isEmpty && aiConfig.isConfigured {
                            Task { await runAISearch() }
                        }
                    }
                if !query.isEmpty {
                    Button {
                        query = ""
                        aiError = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                }
            }
            .padding(10)
            .background(RPGTheme.bgElevated)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    slotPill("全部", isSelected: filterSlot == nil) { filterSlot = nil }
                    ForEach(GearSlot.allCases) { slot in
                        slotPill(slot.displayName, isSelected: filterSlot == slot) {
                            filterSlot = filterSlot == slot ? nil : slot
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RPGTheme.bgCard)
    }

    private var aiSearchBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("AI 自动检索装备参数", systemImage: "sparkles")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.accentGold)
                Spacer()
                Button {
                    showAISettings = true
                } label: {
                    Label(aiConfig.isConfigured ? aiConfig.model : "配置 Key", systemImage: "gearshape.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(aiConfig.isConfigured ? RPGTheme.accentEmerald : RPGTheme.accentCyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background((aiConfig.isConfigured ? RPGTheme.accentEmerald : RPGTheme.accentCyan).opacity(0.14))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if !trimmedQuery.isEmpty {
                Button {
                    if aiConfig.isConfigured {
                        Task { await runAISearch() }
                    } else {
                        showAISettings = true
                    }
                } label: {
                    HStack(spacing: 8) {
                        if isAISearching {
                            ProgressView()
                                .tint(.black)
                                .scaleEffect(0.85)
                            Text("AI 正在检索「\(trimmedQuery)」...")
                        } else {
                            Image(systemName: "sparkles")
                            Text(aiConfig.isConfigured ? "用 AI 搜索「\(trimmedQuery)」" : "配置 API Key 后用 AI 搜索")
                        }
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RPGTheme.accentGold)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isAISearching)
            } else {
                Text("百科没收录的型号（如 始祖鸟 Gamma MX Hoody）可直接输入后点击 AI 检索，自动生成六维属性、温区、克重与面料。")
                    .font(.system(size: 11))
                    .foregroundStyle(RPGTheme.textSecondary)
            }
        }
        .padding(12)
        .rpgCard(borderColor: RPGTheme.accentGold.opacity(0.35))
    }

    private func runAISearch() async {
        isAISearching = true
        aiError = nil
        defer { isAISearching = false }
        do {
            let result = try await AIGearSearchService.searchGearWithGroundings(query: trimmedQuery, config: aiConfig)
            await openDraftWithImage(result.item, groundedURLs: result.groundedURLs)
        } catch {
            aiError = error.localizedDescription
        }
    }

    private func openDraftWithImage(_ base: GearItem, groundedURLs: [String] = []) async {
        // 如果已有内置离线图，直接秒开表单，无需联网阻塞等待
        if base.bundledImageName != nil || base.primaryColor.bundledImageName != nil {
            draftToConfirm = base
            return
        }
        let res = await AIGearSearchService.enrichItemWithCandidates(for: base, groundedURLs: groundedURLs)
        var enriched = res.item
        if enriched.bundledImageName == nil {
            // 依次尝试下载最匹配的前 3 张候选图（带防盗链缩略图兜底），确保录入表单里直接有图
            for candidate in res.candidates.prefix(3) {
                if let savedFile = await ImageStorage.downloadAndSave(
                    from: candidate.imageURL,
                    fallbackURL: candidate.thumbnailURL
                ) {
                    enriched.imageFileName = savedFile
                    enriched.remoteImageURL = candidate.imageURL
                    break
                }
            }
            if enriched.imageFileName == nil, let imgURL = enriched.remoteImageURL {
                if let savedFile = await ImageStorage.downloadAndSave(from: imgURL) {
                    enriched.imageFileName = savedFile
                }
            }
        }
        draftToConfirm = enriched
    }

    private func catalogRow(_ entry: GearCatalogEntry) -> some View {
        HStack(spacing: 12) {
            Group {
                if let bundled = ImageStorage.loadBundled(named: entry.bundledImageName ?? entry.defaultColors.first?.bundledImageName) {
                    Image(uiImage: bundled)
                        .resizable()
                        .scaledToFill()
                } else if let imgStr = entry.imageURL ?? entry.defaultColors.first?.imageURL,
                   let url = URL(string: imgStr) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            catalogIconPlaceholder(entry)
                        }
                    }
                } else {
                    catalogIconPlaceholder(entry)
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(entry.rarity.color.opacity(0.65), lineWidth: 1.2)
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.brand)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(RPGTheme.textMuted)
                    RarityBadge(rarity: entry.rarity)
                }
                Text(entry.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                HStack(spacing: 8) {
                    Text(entry.tempRange.displayText)
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentCyan)
                    Text("\(entry.defaultColors.count) 色")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(RPGTheme.textSecondary)
                    Text("参考 \(ArmoryFormat.cny(entry.retailPriceCNY))")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentGold)
                }
            }
            Spacer()
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(RPGTheme.accentGold)
        }
        .padding(.vertical, 3)
    }

    private func catalogIconPlaceholder(_ entry: GearCatalogEntry) -> some View {
        ZStack {
            (entry.defaultColors.first?.swiftUIColor ?? RPGTheme.bgElevated).opacity(0.65)
            Image(systemName: entry.slot.sfSymbol)
                .foregroundStyle(.white)
        }
    }

    private func slotPill(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? .black : RPGTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? RPGTheme.accentGold : RPGTheme.bgElevated)
                .clipShape(Capsule())
        }
    }
}
