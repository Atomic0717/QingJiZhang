import SwiftUI

@main
struct QingJiZhangApp: App {
    @StateObject private var store = LedgerStore()
    @AppStorage("appearanceMode") private var appearanceModeRaw: String = AppearanceMode.system.rawValue

    private var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: appearanceModeRaw) ?? .system
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                LedgerTabView()
                    .tabItem {
                        Label("明细", systemImage: "list.bullet.rectangle.portrait")
                    }

                StatisticsTabView()
                    .tabItem {
                        Label("统计", systemImage: "chart.pie")
                    }

                SettingsTabView()
                    .tabItem {
                        Label("设置", systemImage: "gearshape")
                    }
            }
            .environmentObject(store)
            .preferredColorScheme(appearanceMode.colorScheme)
            .environment(\.locale, Locale(identifier: "zh_CN"))
        }
    }
}
