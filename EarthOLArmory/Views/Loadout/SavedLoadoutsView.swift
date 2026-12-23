import SwiftUI
import ArmoryCore

/// 收藏的套装列表
struct SavedLoadoutsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.savedLoadouts.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 40))
                            .foregroundStyle(RPGTheme.textMuted)
                        Text("还没有收藏套装")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(RPGTheme.textSecondary)
                        Text("在智能出装工坊点击「收藏套装」即可保存常用搭配。")
                            .font(.caption)
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(viewModel.savedLoadouts) { loadout in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(loadout.name)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(RPGTheme.textPrimary)
                                    Spacer()
                                    Text("\(Int(loadout.score.rounded()))分")
                                        .font(.system(size: 12, weight: .bold).monospacedDigit())
                                        .foregroundStyle(RPGTheme.accentGold)
                                }
                                Text("\(loadout.scene.displayName) · \(loadout.harmonyLabel) · 已穿 \(loadout.timesEquipped) 次")
                                    .font(.caption)
                                    .foregroundStyle(RPGTheme.textSecondary)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(loadout.itemIDsBySlot.keys.sorted(by: { $0.sortOrder < $1.sortOrder })) { slot in
                                            if let id = loadout.itemIDsBySlot[slot], let item = viewModel.item(for: id) {
                                                GearThumbnailView(item: item, size: 42, cornerRadius: 8)
                                            }
                                        }
                                    }
                                }

                                Button {
                                    viewModel.equipSavedLoadout(loadout)
                                    dismiss()
                                } label: {
                                    Label("穿上这套", systemImage: "checkmark.shield.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(RPGTheme.accentGold)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                            .padding(.vertical, 6)
                            .listRowBackground(RPGTheme.bgCard)
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                viewModel.deleteSavedLoadout(viewModel.savedLoadouts[idx])
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("收藏套装")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
