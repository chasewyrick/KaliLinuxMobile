import SwiftUI
import UIKit

struct MainTabView: View {
    @EnvironmentObject private var app: AppViewModel

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(hex: 0x080D15)
        appearance.shadowColor = UIColor(hex: 0x2BA6FF).withAlphaComponent(0.22)

        let itemAppearance = UITabBarItemAppearance()
        itemAppearance.normal.iconColor = UIColor(hex: 0x6A7C96)
        itemAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor(hex: 0x6A7C96)]
        itemAppearance.selected.iconColor = UIColor(hex: 0x2BA6FF)
        itemAppearance.selected.titleTextAttributes = [.foregroundColor: UIColor(hex: 0x6FD0FF)]
        appearance.stackedLayoutAppearance = itemAppearance

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        TabView(selection: $app.selectedTab) {
            DashboardView()
                .tag(AppTab.dashboard)
                .tabItem {
                    Label("Home", systemImage: "square.grid.2x2.fill")
                }

            TerminalScreen()
                .tag(AppTab.terminal)
                .tabItem {
                    Label("Terminal", systemImage: "terminal.fill")
                }

            ToolsView()
                .tag(AppTab.tools)
                .tabItem {
                    Label("Tools", systemImage: "wrench.and.screwdriver.fill")
                }

            GuideView()
                .tag(AppTab.guide)
                .tabItem {
                    Label("Guide", systemImage: "book.fill")
                }

            SettingsView()
                .tag(AppTab.settings)
                .tabItem {
                    Label("Servers", systemImage: "server.rack")
                }
        }
        .tint(KaliTheme.accent)
    }
}
