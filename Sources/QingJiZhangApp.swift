import SwiftUI

@main
struct QingJiZhangApp: App {
    @StateObject private var store = LedgerStore()
    @ObservedObject private var draftCoordinator = PendingDraftCoordinator.shared
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("appearanceMode") private var appearanceModeRaw: String = AppearanceMode.system.rawValue
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("backupReminderDays") private var backupReminderDays: Int = BackupReminderInterval.biweekly.rawValue

    private var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: appearanceModeRaw) ?? .system
    }

    private var themeAccent: Color {
        (ThemeColorOption(rawValue: themeColorRaw) ?? .blue).color
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                LedgerTabView()
                    .tabItem {
                        Label("明细", systemImage: "list.bullet.rectangle.portrait")
                    }

                CategoriesTabView()
                    .tabItem {
                        Label("分类", systemImage: "square.grid.2x2")
                    }

                StatisticsTabView()
                    .tabItem {
                        Label("统计", systemImage: "chart.pie")
                    }

                SettingsTabView()
                    .tabItem {
                        Label("设置", systemImage: "gearshape")
                    }
                    .badge(store.needsBackupReminder(intervalDays: backupReminderDays) ? "!" : nil)
            }
            .environmentObject(store)
            .tint(themeAccent)
            .preferredColorScheme(appearanceMode.colorScheme)
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .sheet(item: $draftCoordinator.pendingDraft) { draft in
                AddTransactionSheet(draft: draft)
                    .environmentObject(store)
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active {
                    store.reloadFromDisk()
                    store.processDueRecurringRules()
                }
            }
        }
    }
}
