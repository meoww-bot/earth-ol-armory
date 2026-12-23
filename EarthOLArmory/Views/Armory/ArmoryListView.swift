import SwiftUI
import ArmoryCore

/// 装备库背包网格页（支持槽位筛选、稀有度筛选、搜索与多维度排序）
struct ArmoryListView: View {
    @ObservedObject var viewModel: AppViewModel
    var onOpenAddGear: () -> Void

    @State private var selectedSlot: GearSlot? = nil
    @State private var selectedRarity: GearRarity? = nil
    @State private var onlyAlerts = false
    @State private var searchText = ""
    @State private var sortOption: SortOption = .powerDesc
    @State private var selectedItem: GearItem?

    enum SortOption: String, CaseIterable, Identifiable {
        case powerDesc = "战力从高到低"
        case durabilityAsc = "耐久从低到高"
        case cpwAsc = "单次成本最低"
        case priceDesc = "价格从高到低"
        case recent = "最新购入"
        var id: String { rawValue }
    }

    var filteredItems: [GearItem] {
        var result = viewModel.items
        if let selectedSlot {
            result = result.filter { $0.slot == selectedSlot }
        }
        if let selectedRarity {
            result = result.filter { $0.rarity == selectedRarity }
        }
        if onlyAlerts {
            result = result.filter { $0.needsWash || $0.needsRepairWarning }
        }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            result = result.filter {
                $0.name.lowercased().contains(q) ||
                $0.brand.lowercased().contains(q) ||
                $0.modelCode.lowercased().contains(q) ||
                $0.primaryColor.name.lowercased().contains(q) ||
                $0.material.displayName.lowercased().contains(q)
            }
        }
        switch sortOption {
        case .powerDesc: result.sort { $0.powerScore > $1.powerScore }
        case .durabilityAsc: result.sort { $0.durabilityPercentage < $1.durabilityPercentage }
        case .cpwAsc: result.sort { $0.costPerWearCNY < $1.costPerWearCNY }
        case .priceDesc: result.sort { $0.priceInCNY > $1.priceInCNY }
        case .recent: result.sort { $0.purchaseDate > $1.purchaseDate }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            filterHeader
            if filteredItems.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(filteredItems) { item in
                            Button {
                                selectedItem = item
                            } label: {
                                GearCardView(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                }
            }
        }
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .navigationTitle("装备库 (\(filteredItems.count))")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜索装备 / 品牌 / 颜色 / 面料")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Picker("排序", selection: $sortOption) {
                        ForEach(SortOption.allCases) { opt in
                            Text(opt.rawValue).tag(opt)
                        }
                    }
                    Divider()
                    Picker("稀有度", selection: $selectedRarity) {
                        Text("全部稀有度").tag(GearRarity?.none)
                        ForEach(GearRarity.allCases.reversed()) { r in
                            Text(r.displayName).tag(Optional(r))
                        }
                    }
                    Toggle("仅看需养护/受损", isOn: $onlyAlerts)
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundStyle(RPGTheme.accentGold)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onOpenAddGear) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(RPGTheme.accentGold)
                }
            }
        }
        .sheet(item: $selectedItem) { item in
            GearDetailView(viewModel: viewModel, itemID: item.id)
        }
    }

    private var filterHeader: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                slotChip(title: "全部", isSelected: selectedSlot == nil) {
                    selectedSlot = nil
                }
                ForEach(GearSlot.allCases) { slot in
                    slotChip(title: slot.displayName, isSelected: selectedSlot == slot) {
                        selectedSlot = selectedSlot == slot ? nil : slot
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(RPGTheme.bgCard.opacity(0.6))
    }

    private func slotChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? .black : RPGTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? RPGTheme.accentGold : RPGTheme.bgElevated)
                .clipShape(Capsule())
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "backpack")
                .font(.system(size: 46))
                .foregroundStyle(RPGTheme.textMuted)
            Text("当前筛选下没有装备")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(RPGTheme.textSecondary)
            Button(action: onOpenAddGear) {
                Label("录入新装备", systemImage: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(RPGTheme.accentGold)
                    .clipShape(Capsule())
            }
            Spacer()
        }
    }
}
