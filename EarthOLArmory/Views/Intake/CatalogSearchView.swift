import SwiftUI
import ArmoryCore

/// 名称资料搜索（内置 30+ 户外与日常经典装备百科，一键选中进入表单微调并入库）
struct CatalogSearchView: View {
    @ObservedObject var viewModel: AppViewModel
    var onComplete: () -> Void

    @State private var query = ""
    @State private var filterSlot: GearSlot? = nil
    @State private var draftToConfirm: GearItem?

    var results: [GearCatalogEntry] {
        GearCatalogService.search(query: query, slot: filterSlot)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(RPGTheme.textMuted)
                    TextField("搜索品牌/型号/面料（如 始祖鸟、Beta LT、XT-6）", text: $query)
                        .foregroundStyle(RPGTheme.textPrimary)
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button {
                            query = ""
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

            if results.isEmpty {
                VStack(spacing: 14) {
                    Spacer()
                    Text("百科暂未收录「\(query)」")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(RPGTheme.textSecondary)
                    Button {
                        let inferred = AttributeInferrer.infer(from: query)
                        draftToConfirm = GearItem(
                            name: query,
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
                        Label("用智能推断创建「\(query)」", systemImage: "wand.and.stars")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(RPGTheme.accentGold)
                            .clipShape(Capsule())
                    }
                    Spacer()
                }
                .padding()
            } else {
                List(results) { entry in
                    Button {
                        draftToConfirm = entry.toGearItem()
                    } label: {
                        catalogRow(entry)
                    }
                    .listRowBackground(RPGTheme.bgCard)
                }
                .scrollContentBackground(.hidden)
            }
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
    }

    private func catalogRow(_ entry: GearCatalogEntry) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill((entry.defaultColors.first?.swiftUIColor ?? RPGTheme.bgElevated).opacity(0.65))
                    .frame(width: 48, height: 48)
                Image(systemName: entry.slot.sfSymbol)
                    .foregroundStyle(.white)
            }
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
                    Text(ArmoryFormat.weight(entry.weightGrams))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(RPGTheme.textMuted)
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
