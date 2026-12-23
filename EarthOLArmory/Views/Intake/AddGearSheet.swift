import SwiftUI
import ArmoryCore

/// 三合一装备录入中心：名称搜索（含 AI 自动检索）置于首位
struct AddGearSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    @State private var selectedMode: IntakeMode = .search

    enum IntakeMode: String, CaseIterable, Identifiable {
        case search = "名称搜索"
        case manual = "拍照/手动"
        case url = "官网链接"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("录入方式", selection: $selectedMode) {
                    ForEach(IntakeMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(RPGTheme.bgCard)

                switch selectedMode {
                case .search:
                    CatalogSearchView(viewModel: viewModel) {
                        dismiss()
                    }
                case .manual:
                    ManualGearFormView(viewModel: viewModel, editingItem: nil, embedInParentNav: true) {
                        dismiss()
                    }
                case .url:
                    URLImportView(viewModel: viewModel) {
                        dismiss()
                    }
                }
            }
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("录入新装备")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
