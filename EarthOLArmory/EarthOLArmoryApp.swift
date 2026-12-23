import SwiftUI

@main
struct EarthOLArmoryApp: App {
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            RootTabView(viewModel: viewModel)
                .preferredColorScheme(.dark)
        }
    }
}
