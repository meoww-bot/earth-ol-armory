import SwiftUI
import ArmoryCore

/// 三合一装备录入中心：拍照/手动录入、名称资料搜索、官网链接导入
struct AddGearSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    @State private var selectedMode: IntakeMode = .manual

    enum IntakeMode: String, CaseIterable, Identifiable {
        case manual = "拍照/手动"
        case search = "名称搜索"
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
                case .manual:
                    ManualGearFormView(viewModel: viewModel, editingItem: nil, embedInParentNav: true) {
                        dismiss()
                    }
                case .search:
                    CatalogSearchView(viewModel: viewModel) {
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
