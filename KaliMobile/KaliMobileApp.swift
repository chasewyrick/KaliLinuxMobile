import SwiftUI

@main
struct KaliMobileApp: App {
    @StateObject private var app = AppViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .preferredColorScheme(.dark)
                .tint(KaliTheme.accent)
        }
    }
}
