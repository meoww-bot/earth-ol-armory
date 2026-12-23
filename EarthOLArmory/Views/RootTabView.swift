import SwiftUI

struct RootTabView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var selectedTab = 0
    @State private var showAddGear = false

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                NavigationStack {
                    DashboardView(
                        viewModel: viewModel,
                        onJumpToBuilder: { selectedTab = 2 },
                        onOpenAddGear: { showAddGear = true }
                    )
                }
                .tabItem {
                    Label("总览", systemImage: "shield.lefthalf.filled")
                }
                .tag(0)

                NavigationStack {
                    ArmoryListView(
                        viewModel: viewModel,
                        onOpenAddGear: { showAddGear = true }
                    )
                }
                .tabItem {
                    Label("装备库", systemImage: "square.grid.2x2.fill")
                }
                .tag(1)

                NavigationStack {
                    OutfitBuilderView(viewModel: viewModel)
                }
                .tabItem {
                    Label("智能出装", systemImage: "sparkles")
                }
                .tag(2)

                NavigationStack {
                    ArmoryStatsView(viewModel: viewModel)
                }
                .tabItem {
                    Label("统计", systemImage: "chart.bar.fill")
                }
                .tag(3)
            }
            .tint(RPGTheme.accentGold)

            if let toast = viewModel.activeBannerMessage {
                Text(toast)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(RPGTheme.accentGold)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: viewModel.activeBannerMessage)
        .sheet(isPresented: $showAddGear) {
            AddGearSheet(viewModel: viewModel)
        }
    }
}
