import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppViewModel

    var body: some View {
        ZStack {
            KaliBackground()

            if app.authorizationAccepted {
                MainTabView()
                    .transition(.opacity)
                    .task {
                        await app.bootstrap()
                    }
            } else {
                AuthorizationView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: app.authorizationAccepted)
    }
}
