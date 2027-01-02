import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsTabView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("appearanceMode") private var appearanceModeRaw: String = AppearanceMode.system.rawValue
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue
    @AppStorage("backupReminderDays") private var backupReminderDays: Int = BackupReminderInterval.biweekly.rawValue

    @State private var showBudgetSheet = false

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var themeAccent: Color {
        currentTheme.color
    }

    private var needsBackup: Bool {
        store.needsBackupReminder(intervalDays: backupReminderDays)
    }

    private var backupRowSubtitle: String {
        if let folder = store.syncFolderName {
            return "云盘：\(folder)"
        }
        return needsBackup ? "建议备份" : "本地"
    }

    var body: some View {
        NavigationStack {
            List {
                // Budget & Recurring
                Section("账本配置") {
                    Button {
                        showBudgetSheet = true
                    } label: {
                        HStack {
                            Label {
                                Text("月度预算")
                                    .foregroundStyle(Color.primary)
                            } icon: {
                                Image(systemName: "chart.bar.doc.horizontal")
                                    .foregroundStyle(themeAccent)
                            }
                            Spacer()
                            Text(store.monthlyBudget > 0 ? Formatters.currency(store.monthlyBudget) : "未设置")
                                .foregroundStyle(Color.secondary)
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                        }
                    }

                    NavigationLink {
                        RecurringRulesView()
                            .environmentObject(store)
                    } label: {
                        HStack {
                            Label("周期固定账单", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            let activeCount = store.recurringRules.filter { $0.isEnabled }.count
                            Text(activeCount > 0 ? "\(activeCount) 条生效" : "未添加")
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }

                // Appearance & Theme Dedicated Subpage Entry (swapped before Data Management)
                Section("个性化") {
                    NavigationLink {
                        AppearanceThemeView()
                    } label: {
                        HStack {
                            Label {
                                Text("外观与主题")
                                    .foregroundStyle(Color.primary)
                            } icon: {
                                Image(systemName: "paintbrush.fill")
                                    .foregroundStyle(themeAccent)
                            }
                            Spacer()
                            Text("\(themeStyle.title) · \(currentTheme.title)")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }

                // Unified Data & Backup Entry
                Section("数据管理") {
                    NavigationLink {
                        DataBackupView()
                            .environmentObject(store)
                    } label: {
                        HStack {
                            Label("数据与备份", systemImage: "externaldrive.badge.icloud")
                            Spacer()
                            Text(backupRowSubtitle)
                                .font(.subheadline)
                                .foregroundStyle(needsBackup ? Color.orange : Color.secondary)
                            if needsBackup {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 8, height: 8)
                            }
                        }
                    }
                }

                // Lab: Shortcuts & Tips Guide (placed right above About)
                Section("实验室") {
                    NavigationLink {
                        ShortcutsGuideView()
                    } label: {
                        Label("快捷指令自动化", systemImage: "bolt.circle")
                    }

                    NavigationLink {
                        TipsGuideView()
                    } label: {
                        HStack {
                            Label {
                                Text("使用提示")
                                    .foregroundStyle(Color.primary)
                            } icon: {
                                Image(systemName: "lightbulb.fill")
                                    .foregroundStyle(themeAccent)
                            }
                            Spacer()
                            Text("功能说明书")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }

                // About
                Section("关于") {
                    HStack {
                        Text("应用版本")
                        Spacer()
                        Text("轻记账 v1.4.4")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(currentTheme.effectivePageBackground(style: themeStyle))
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showBudgetSheet) {
                BudgetEditorSheet()
                    .environmentObject(store)
                    .presentationDetents([.medium])
            }
        }
    }
}

// MARK: - Dedicated Appearance & Theme Settings Page

struct AppearanceThemeView: View {
    @AppStorage("appearanceMode") private var appearanceModeRaw: String = AppearanceMode.system.rawValue
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue

    @State private var rippleColor: Color = .clear
    @State private var rippleScale: CGFloat = 0.01
    @State private var rippleOpacity: Double = 0
    @State private var cardBounceScale: CGFloat = 1.0
    @State private var cardTiltDegrees: Double = 0

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var isImmersive: Bool {
        themeStyle == .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var availableColors: [ThemeColorOption] {
        isImmersive ? ThemeColorOption.allCases : ThemeColorOption.classicColors
    }

    private var appearanceSelectionBinding: Binding<String> {
        Binding(
            get: { appearanceModeRaw },
            set: { newVal in
                guard newVal != appearanceModeRaw else { return }
                let gen = UIImpactFeedbackGenerator(style: .soft)
                gen.impactOccurred()
                triggerPreviewWave(color: currentTheme.buttonColor, tilt: 3.5)
                WindowTransitionHelper.crossDissolve(duration: 0.36) {
                    appearanceModeRaw = newVal
                }
            }
        )
    }

    private func triggerPreviewWave(color: Color, tilt: Double = 4.5) {
        rippleColor = color
        rippleScale = 0.08
        rippleOpacity = 0.45

        withAnimation(.spring(response: 0.22, dampingFraction: 0.65)) {
            cardBounceScale = 0.965
            cardTiltDegrees = tilt
        }
        withAnimation(.easeOut(duration: 0.52)) {
            rippleScale = 2.6
            rippleOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) {
                cardBounceScale = 1.0
                cardTiltDegrees = 0
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Live Mini Preview Card (unclipped in ScrollView!)
                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("实时效果预览")
                    livePreviewCard
                }

                // Appearance Mode
                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("外观模式")
                    Picker("外观模式", selection: appearanceSelectionBinding) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                // Theme Style Switcher (Immersive vs Classic Pure)
                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("主题风格")
                    VStack(spacing: 0) {
                        ForEach(Array(ThemeStyle.allCases.enumerated()), id: \.element.id) { idx, style in
                            let selected = themeStyle == style
                            Button {
                                guard themeStyle != style else { return }
                                let gen = UIImpactFeedbackGenerator(style: .light)
                                gen.impactOccurred()
                                let targetColor = ThemeColorOption.resolved(raw: themeColorRaw, style: style)
                                triggerPreviewWave(color: targetColor.buttonColor, tilt: style == .immersive ? 5.0 : -5.0)
                                withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                                    themeStyleRaw = style.rawValue
                                    if style == .classic {
                                        themeColorRaw = targetColor.rawValue
                                    }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(style == .immersive ? currentTheme.buttonColor : Color(.tertiarySystemFill))
                                            .frame(width: 38, height: 38)
                                        Image(systemName: style == .immersive ? "sparkles" : "square.fill.on.square.fill")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(style == .immersive ? currentTheme.onButtonColor : currentTheme.color)
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(style.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(Color.primary)
                                            Text(style == .immersive ? "7 色可选" : "4 色精选")
                                                .font(.caption2.weight(.medium))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(currentTheme.color.opacity(0.13), in: Capsule())
                                                .foregroundStyle(currentTheme.color)
                                        }
                                        Text(style.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(Color.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(selected ? currentTheme.color : Color.secondary.opacity(0.4))
                                        .scaleEffect(selected ? 1.06 : 1.0)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(BouncyButtonStyle(scale: 0.98))

                            if idx < ThemeStyle.allCases.count - 1 {
                                Divider()
                                    .padding(.leading, 64)
                            }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                // Color Palette (7 colors in 4-col grid for Immersive, 4 curated colors in 1 row for Classic Pure)
                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle(isImmersive ? "沉浸主题色（7 套）" : "经典纯色（4 套）")
                    VStack(alignment: .leading, spacing: 12) {
                        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(availableColors) { option in
                                let isSelected = currentTheme == option
                                Button {
                                    guard themeColorRaw != option.rawValue else { return }
                                    let gen = UIImpactFeedbackGenerator(style: .light)
                                    gen.impactOccurred()
                                    triggerPreviewWave(color: option.buttonColor, tilt: 4.0)
                                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                                        themeColorRaw = option.rawValue
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Circle()
                                                .strokeBorder(option.color, lineWidth: 2.2)
                                                .frame(width: 44, height: 44)
                                                .scaleEffect(isSelected ? 1.0 : 0.72)
                                                .opacity(isSelected ? 1.0 : 0.0)
                                            Circle()
                                                .fill(Color(hex: option.swatchHex))
                                                .frame(width: 34, height: 34)
                                                .scaleEffect(isSelected ? 1.04 : 0.96)
                                            if isSelected {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(option.onButtonColor)
                                                    .transition(.scale.combined(with: .opacity))
                                            }
                                        }
                                        .frame(width: 44, height: 44)

                                        Text(option.title)
                                            .font(.caption2.weight(isSelected ? .semibold : .regular))
                                            .foregroundStyle(isSelected ? option.color : Color.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(BouncyButtonStyle(scale: 0.90))
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Text(
                        isImmersive
                            ? "沉浸换肤会同步更改明细/资产/统计顶部渐变总览卡、全站按钮以及页面柔和背景底色。"
                            : "经典纯色延续 v1.4.0 极简纯白/深灰卡片与系统净底色，仅在图标、按钮和关键选中态以强调色点缀。"
                    )
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .padding(.horizontal, 6)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(currentTheme.effectivePageBackground(style: themeStyle).ignoresSafeArea())
        .animation(.easeInOut(duration: 0.36), value: themeColorRaw)
        .animation(.easeInOut(duration: 0.36), value: themeStyleRaw)
        .navigationTitle("外观与主题")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.secondary)
            .padding(.horizontal, 6)
    }

    private var livePreviewCard: some View {
        VStack(spacing: 12) {
            ZStack {
                if isImmersive {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("本月支出")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(currentTheme.heroSecondaryText)
                            Spacer()
                            Text("筛选")
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(currentTheme.heroSubtleSurface, in: Capsule())
                                .foregroundStyle(currentTheme.heroPrimaryText)
                        }
                        Text("¥2,480.00")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(currentTheme.heroPrimaryText)
                        HStack(spacing: 18) {
                            Text("收入 ¥8,500.00")
                                .font(.caption)
                                .foregroundStyle(currentTheme.heroSecondaryText)
                            Text("结余 ¥6,020.00")
                                .font(.caption)
                                .foregroundStyle(currentTheme.heroSecondaryText)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(currentTheme.heroGradient)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("本月支出")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.secondary)
                            Spacer()
                            Text("筛选")
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(currentTheme.color.opacity(0.14), in: Capsule())
                                .foregroundStyle(currentTheme.color)
                        }
                        Text("¥2,480.00")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color.primary)
                        HStack(spacing: 18) {
                            Text("收入 ¥8,500.00")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.green)
                            Text("结余 ¥6,020.00")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.primary)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                }
            }
            .overlay(
                Circle()
                    .fill(rippleColor)
                    .scaleEffect(rippleScale)
                    .opacity(rippleOpacity)
                    .allowsHitTesting(false)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: isImmersive ? currentTheme.shadowColor : Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
            .scaleEffect(cardBounceScale)
            .rotation3DEffect(.degrees(cardTiltDegrees), axis: (x: 0.4, y: 1.0, z: 0), perspective: 0.65)

            HStack(spacing: 10) {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle.fill")
                        .font(.caption)
                    Text("主按钮效果")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(currentTheme.buttonColor, in: Capsule())
                .foregroundStyle(currentTheme.onButtonColor)

                Text("#标签胶囊")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        isImmersive ? currentTheme.buttonColor.opacity(0.16) : Color(.tertiarySystemFill),
                        in: Capsule()
                    )
                    .foregroundStyle(currentTheme.color)

                Spacer()

                Text("\(themeStyle.title) · \(currentTheme.title)")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Unified Data & Backup View (with iCloud Drive Sync Folder)

struct DataBackupView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue
    @AppStorage("backupReminderDays") private var backupReminderDays: Int = BackupReminderInterval.biweekly.rawValue
    @AppStorage("autoSyncToCloudFolder") private var autoSyncToCloudFolder: Bool = false

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    enum ImporterMode {
        case syncFolder
        case jsonFile
        case externalBill
    }

    @State private var showExporter = false
    @State private var exportDocument = TextExportDocument(text: "")
    @State private var exportContentType: UTType = .commaSeparatedText
    @State private var exportFilename = "qingjizhang.csv"
    @State private var isExportingJSONBackup = false

    @State private var showImporter = false
    @State private var importerMode: ImporterMode = .jsonFile
    @State private var pendingImportData: Data?
    @State private var pendingImportFromCloud = false
    @State private var showImportModeDialog = false
    @State private var billImportPreview: BillImportPreview?

    @State private var showClearConfirm = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var needsBackup: Bool {
        store.needsBackupReminder(intervalDays: backupReminderDays)
    }

    private var lastBackupSubtitle: String {
        if let last = store.lastBackupDate {
            let days = store.daysSinceLastBackup() ?? 0
            let dateStr = Formatters.fullDateFormatter.string(from: last)
            return days == 0 ? "今天已备份（\(dateStr)）" : "\(dateStr)（已过去 \(days) 天）"
        }
        return "尚未备份过数据"
    }

    private var lastCloudSyncText: String {
        if let date = store.lastCloudSyncDate {
            return Formatters.dateTimeFormatter.string(from: date)
        }
        return "尚未同步"
    }

    var body: some View {
        List {
            if needsBackup {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.title3)
                                .foregroundStyle(Color.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("建议立即备份账单数据")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                Text(lastBackupSubtitle)
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                        }

                        Button {
                            if store.hasSyncFolderBound {
                                performCloudBackup()
                            } else {
                                triggerJSONBackupExport()
                            }
                        } label: {
                            Text(store.hasSyncFolderBound ? "一键备份到 iCloud 云盘" : "立即导出 JSON 备份")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color.orange, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }
            }

            // iCloud Drive Sync Folder (works on TrollStore + SideStore without paid entitlement!)
            Section {
                if let folderName = store.syncFolderName, store.hasSyncFolderBound {
                    HStack {
                        Label("已绑定文件夹", systemImage: "icloud.fill")
                        Spacer()
                        Text(folderName)
                            .foregroundStyle(Color.secondary)
                    }

                    HStack {
                        Text("最近云端同步")
                        Spacer()
                        Text(lastCloudSyncText)
                            .foregroundStyle(Color.secondary)
                            .monospacedDigit()
                    }

                    Button {
                        performCloudBackup()
                    } label: {
                        Label("立即备份到 iCloud 云盘", systemImage: "icloud.and.arrow.up")
                    }

                    Button {
                        pendingImportFromCloud = true
                        showImportModeDialog = true
                    } label: {
                        Label("从 iCloud 云盘拉取恢复", systemImage: "icloud.and.arrow.down")
                    }

                    Toggle(isOn: $autoSyncToCloudFolder) {
                        Label("记账后自动更新云盘备份", systemImage: "arrow.clockwise.icloud")
                    }

                    Button {
                        importerMode = .syncFolder
                        showImporter = true
                    } label: {
                        Label("更换同步文件夹", systemImage: "folder")
                    }

                    Button(role: .destructive) {
                        store.clearSyncFolderBinding()
                    } label: {
                        Label("解除云盘文件夹绑定", systemImage: "xmark.icloud")
                    }
                } else {
                    Button {
                        importerMode = .syncFolder
                        showImporter = true
                    } label: {
                        Label("绑定 iCloud 云盘备份文件夹", systemImage: "icloud.and.arrow.up")
                    }
                }
            } header: {
                Text("iCloud 云盘备份与同步")
            } footer: {
                Text("在系统「文件」里选择「iCloud 云盘」下的任意文件夹（如新建「轻记账」文件夹）绑定一次即可。无需付费开发者权限，巨魔与 SideStore 均可一键静默备份，多台设备绑定同一文件夹即可跨机同步。")
            }

            // Third-Party Bill Import (WeChat / Alipay)
            Section {
                Button {
                    importerMode = .externalBill
                    showImporter = true
                } label: {
                    Label("导入微信 / 支付宝官方账单", systemImage: "tray.and.arrow.down")
                }
            } header: {
                Text("微信 / 支付宝账单导入")
            } footer: {
                Text("支持微信新版 .xlsx / .csv 与支付宝 .csv（自动兼容 GBK 编码）。自动按订单号防重、按商户智能分类，导入前可预览确认。")
            }

            // Manual Export & Import
            Section {
                Button {
                    let dateTag = Formatters.filenameDateFormatter.string(from: Date())
                    exportDocument = TextExportDocument(text: store.generateCSV())
                    exportContentType = .commaSeparatedText
                    exportFilename = "轻记账_\(dateTag).csv"
                    isExportingJSONBackup = false
                    showExporter = true
                } label: {
                    Label("导出 CSV 表格（Excel / Numbers）", systemImage: "tablecells")
                }

                Button {
                    triggerJSONBackupExport()
                } label: {
                    Label("手动导出 JSON 完整备份", systemImage: "arrow.up.doc")
                }

                Button {
                    importerMode = .jsonFile
                    showImporter = true
                } label: {
                    Label("从本地 JSON 文件恢复", systemImage: "arrow.down.doc")
                }

                Picker(selection: $backupReminderDays) {
                    ForEach(BackupReminderInterval.allCases) { interval in
                        Text(interval.title).tag(interval.rawValue)
                    }
                } label: {
                    Label("定期备份提醒", systemImage: "bell.badge")
                }
            } header: {
                Text("手动导出与提醒")
            } footer: {
                Text("上次备份：\(lastBackupSubtitle)。")
            }

            // Data Stats & Danger Zone
            Section("数据统计与清理") {
                HStack {
                    Text("累计账单记录")
                    Spacer()
                    Text("\(store.transactions.count) 笔")
                        .foregroundStyle(Color.secondary)
                        .monospacedDigit()
                }

                HStack {
                    Text("资金账户数量")
                    Spacer()
                    Text("\(store.accounts.count) 个")
                        .foregroundStyle(Color.secondary)
                        .monospacedDigit()
                }

                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    Label("清空所有账单记录", systemImage: "trash")
                }
                .disabled(store.transactions.isEmpty)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(currentTheme.effectivePageBackground(style: themeStyle))
        .navigationTitle("数据与备份")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: exportContentType,
            defaultFilename: exportFilename
        ) { result in
            switch result {
            case .success:
                if isExportingJSONBackup {
                    store.markBackupCompleted()
                }
                showInfoAlert(title: "导出成功", message: "文件已保存到指定位置。")
            case .failure(let error):
                showInfoAlert(title: "导出失败", message: error.localizedDescription)
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: allowedImporterTypes,
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                if importerMode == .syncFolder {
                    do {
                        let name = try store.bindSyncFolder(url: url)
                        showInfoAlert(title: "绑定成功", message: "已绑定文件夹「\(name)」，现在可以一键静默备份到 iCloud 云盘了。")
                    } catch {
                        showInfoAlert(title: "绑定失败", message: error.localizedDescription)
                    }
                } else if importerMode == .externalBill {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessed { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        let data = try Data(contentsOf: url)
                        let preview = try BillImporter.parse(
                            data: data,
                            filename: url.lastPathComponent,
                            categories: store.categories,
                            accounts: store.accounts,
                            existingTransactions: store.transactions
                        )
                        billImportPreview = preview
                    } catch {
                        showInfoAlert(title: "解析失败", message: error.localizedDescription)
                    }
                } else {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessed { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        pendingImportData = try Data(contentsOf: url)
                        pendingImportFromCloud = false
                        showImportModeDialog = true
                    } catch {
                        showInfoAlert(title: "读取失败", message: "无法读取所选备份文件：\(error.localizedDescription)")
                    }
                }
            case .failure(let error):
                showInfoAlert(title: "选择失败", message: error.localizedDescription)
            }
        }
        .sheet(item: $billImportPreview) { preview in
            BillImportPreviewSheet(preview: preview) { count in
                showInfoAlert(title: "导入完成", message: "已成功导入 \(count) 笔\(preview.source.rawValue)记录。")
            }
            .environmentObject(store)
        }
        .confirmationDialog("选择恢复方式", isPresented: $showImportModeDialog, titleVisibility: .visible) {
            Button("合并导入（保留现有记录）") {
                performImport(replace: false)
            }
            Button("覆盖恢复（替换全部数据）", role: .destructive) {
                performImport(replace: true)
            }
            Button("取消", role: .cancel) {
                pendingImportData = nil
                pendingImportFromCloud = false
            }
        } message: {
            Text("合并导入只会添加当前不存在的记录；覆盖恢复将清空现有数据并使用备份文件完全替换。")
        }
        .alert("清空所有账单？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认清空", role: .destructive) {
                store.clearAllTransactions()
            }
        } message: {
            Text("此操作会删除全部 \(store.transactions.count) 笔记录且无法恢复，建议先备份。")
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private var allowedImporterTypes: [UTType] {
        switch importerMode {
        case .syncFolder:
            return [.folder]
        case .jsonFile:
            return [.json]
        case .externalBill:
            return [.commaSeparatedText, .plainText, .data, .item]
        }
    }

    private func triggerJSONBackupExport() {
        let dateTag = Formatters.filenameDateFormatter.string(from: Date())
        exportDocument = TextExportDocument(text: store.generateBackupJSON())
        exportContentType = .json
        exportFilename = "轻记账备份_\(dateTag).json"
        isExportingJSONBackup = true
        showExporter = true
    }

    private func performCloudBackup() {
        do {
            _ = try store.backupToSyncFolder(updateReminderDate: true)
            showInfoAlert(title: "云盘备份成功", message: "已将完整账单与资产数据保存至「\(store.syncFolderName ?? "iCloud 云盘")/轻记账_云端备份.json」。")
        } catch {
            showInfoAlert(title: "云盘备份失败", message: error.localizedDescription)
        }
    }

    private func performImport(replace: Bool) {
        if pendingImportFromCloud {
            pendingImportFromCloud = false
            do {
                let count = try store.restoreFromSyncFolder(replaceExisting: replace)
                showInfoAlert(
                    title: "云盘同步成功",
                    message: replace ? "已从云盘恢复 \(count) 笔账单记录。" : "已从云盘合并导入 \(count) 笔新记录。"
                )
            } catch {
                showInfoAlert(title: "云盘读取失败", message: error.localizedDescription)
            }
            return
        }

        guard let data = pendingImportData else { return }
        pendingImportData = nil
        do {
            let count = try store.importBackupJSON(from: data, replaceExisting: replace)
            showInfoAlert(
                title: "恢复成功",
                message: replace ? "已恢复 \(count) 笔账单记录。" : "已成功合并导入 \(count) 笔新记录。"
            )
        } catch {
            showInfoAlert(title: "恢复失败", message: "备份文件格式无效或已损坏。")
        }
    }

    private func showInfoAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }
}

// MARK: - WeChat / Alipay Bill Import Preview Sheet

struct BillImportPreviewSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let preview: BillImportPreview
    let onCompleted: (Int) -> Void

    @State private var syncBalances = false

    var body: some View {
        NavigationStack {
            List {
                Section("识别汇总") {
                    HStack {
                        Text("账单来源")
                        Spacer()
                        Text(preview.source.rawValue)
                            .foregroundStyle(Color.secondary)
                    }
                    HStack {
                        Text("待导入新账单")
                        Spacer()
                        Text("\(preview.newTransactions.count) 笔")
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    if preview.duplicateCount > 0 {
                        HStack {
                            Text("已自动跳过重复")
                            Spacer()
                            Text("\(preview.duplicateCount) 笔")
                                .foregroundStyle(Color.orange)
                                .monospacedDigit()
                        }
                    }
                    if preview.skippedCount > 0 {
                        HStack {
                            Text("已忽略不计收支/失败单")
                            Spacer()
                            Text("\(preview.skippedCount) 笔")
                                .foregroundStyle(Color.secondary)
                                .monospacedDigit()
                        }
                    }
                    HStack {
                        Text("本次支出合计")
                        Spacer()
                        Text(Formatters.currency(preview.totalExpense))
                            .monospacedDigit()
                    }
                    HStack {
                        Text("本次收入合计")
                        Spacer()
                        Text(Formatters.currency(preview.totalIncome))
                            .foregroundStyle(Color.green)
                            .monospacedDigit()
                    }
                }

                Section {
                    Toggle("同步变动对应账户余额", isOn: $syncBalances)
                } footer: {
                    Text("默认关闭：导入历史账单时不会打乱你当前已校准好的微信/支付宝余额；若希望按导入账单增减余额，可手动开启。")
                }

                if !preview.newTransactions.isEmpty {
                    Section("前 \(min(10, preview.newTransactions.count)) 笔预览") {
                        ForEach(preview.newTransactions.prefix(10)) { tx in
                            let cat = store.category(for: tx.categoryId, type: tx.type)
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(cat.color.opacity(0.14))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: cat.icon)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(cat.color)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tx.note.isEmpty ? cat.name : tx.note)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(1)
                                    Text("\(cat.name) · \(Formatters.fullDateFormatter.string(from: tx.date))")
                                        .font(.caption2)
                                        .foregroundStyle(Color.secondary)
                                }
                                Spacer()
                                Text(Formatters.signedCurrency(tx.amount, type: tx.type))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(tx.type == .expense ? Color.primary : Color.green)
                            }
                        }
                    }
                }
            }
            .navigationTitle("导入确认")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认导入") {
                        let count = store.importExternalTransactions(
                            preview.newTransactions,
                            syncAccountBalances: syncBalances
                        )
                        dismiss()
                        onCompleted(count)
                    }
                    .fontWeight(.semibold)
                    .disabled(preview.newTransactions.isEmpty)
                }
            }
        }
    }
}

// MARK: - Recurring Rules Manager

struct RecurringRulesView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue
    @State private var showAddSheet = false
    @State private var toastMessage: String?

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    var body: some View {
        List {
            if store.recurringRules.isEmpty {
                Section {
                    EmptyStateView(
                        title: "暂无周期账单",
                        systemImage: "arrow.triangle.2.circlepath",
                        description: "添加房租、话费、会员订阅或每月工资后，到期打开 App 会自动为你入账。"
                    )
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(store.recurringRules) { rule in
                        let cat = store.category(for: rule.categoryId, type: rule.type)
                        let accName = store.account(for: rule.accountId)?.name
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(cat.color.opacity(0.15))
                                    .frame(width: 38, height: 38)
                                Image(systemName: cat.icon)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(cat.color)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(rule.title.isEmpty ? cat.name : rule.title)
                                    .font(.body.weight(.medium))
                                Text("\(rule.scheduleDescription) · \(cat.name)\(accName != nil ? " · \(accName!)" : "")")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 4) {
                                Text(Formatters.signedCurrency(rule.amount, type: rule.type))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(rule.type == .expense ? Color.primary : Color.green)

                                Toggle("", isOn: Binding(
                                    get: { rule.isEnabled },
                                    set: { _ in store.toggleRecurringRule(id: rule.id) }
                                ))
                                .labelsHidden()
                                .scaleEffect(0.8)
                            }
                        }
                        .padding(.vertical, 2)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.deleteRecurringRule(id: rule.id)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                store.triggerRecurringRuleNow(id: rule.id)
                                toastMessage = "已手动入账：\(rule.title.isEmpty ? cat.name : rule.title)"
                            } label: {
                                Label("立即入账", systemImage: "plus.circle")
                            }
                            .tint(Color.green)
                        }
                    }
                } footer: {
                    Text("左滑可删除规则，右滑可手动立即入账一次。开启状态下到达设定日期后打开 App 自动入账。")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(currentTheme.effectivePageBackground(style: themeStyle))
        .navigationTitle("周期固定账单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddRecurringRuleSheet()
                .environmentObject(store)
        }
        .alert("操作成功", isPresented: Binding(
            get: { toastMessage != nil },
            set: { if !$0 { toastMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(toastMessage ?? "")
        }
    }
}

struct AddRecurringRuleSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    @State private var type: TransactionType = .expense
    @State private var title: String = ""
    @State private var amountText: String = ""
    @State private var categoryId: String = "exp_home"
    @State private var accountId: String = ""
    @State private var frequency: RecurringFrequency = .monthly
    @State private var dayOfPeriod: Int = 1

    private var availableCategories: [Category] {
        store.visibleCategories(for: type)
    }

    private var parsedAmount: Double {
        Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本内容") {
                    Picker("类型", selection: $type) {
                        ForEach(TransactionType.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField("名称（如：房租、话费、生活费、工资）", text: $title)

                    HStack {
                        Text("¥")
                            .foregroundStyle(Color.secondary)
                        TextField("金额", text: $amountText)
                            .keyboardType(.decimalPad)
                    }

                    Picker("分类", selection: $categoryId) {
                        ForEach(availableCategories) { cat in
                            Text(cat.name).tag(cat.id)
                        }
                    }

                    if !store.accounts.isEmpty {
                        Picker("扣款/入账账户", selection: $accountId) {
                            Text("不计入账户").tag("")
                            ForEach(store.accounts) { acc in
                                Text(acc.name).tag(acc.id)
                            }
                        }
                    }
                }

                Section("重复周期") {
                    Picker("频率", selection: $frequency) {
                        ForEach(RecurringFrequency.allCases) { freq in
                            Text(freq.title).tag(freq)
                        }
                    }
                    .pickerStyle(.segmented)

                    if frequency == .monthly {
                        Picker("入账日期", selection: $dayOfPeriod) {
                            ForEach(1...28, id: \.self) { day in
                                Text("每月 \(day) 日").tag(day)
                            }
                        }
                    } else {
                        Picker("入账星期", selection: $dayOfPeriod) {
                            ForEach(1...7, id: \.self) { wd in
                                Text("每\(Formatters.weekdayName(for: wd))").tag(wd)
                            }
                        }
                    }
                }
            }
            .navigationTitle("新增周期账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let rule = RecurringRule(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            amount: (parsedAmount * 100).rounded() / 100,
                            type: type,
                            categoryId: categoryId,
                            accountId: accountId.isEmpty ? nil : accountId,
                            frequency: frequency,
                            dayOfPeriod: dayOfPeriod
                        )
                        store.addRecurringRule(rule)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(parsedAmount <= 0)
                }
            }
            .onChange(of: type) { newType in
                categoryId = store.visibleCategories(for: newType).first?.id ?? (newType == .expense ? "exp_other" : "inc_other")
            }
            .onChange(of: frequency) { newFreq in
                dayOfPeriod = (newFreq == .monthly) ? 1 : 2
            }
        }
    }
}

// MARK: - Shortcuts Guide (Updated for 3-Step Text OCR Chain!)

struct ShortcutsGuideView: View {
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var themeAccent: Color {
        currentTheme.color
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("已内置 3 个系统快捷指令")
                        .font(.headline)
                    Text("无需额外插件、不占多余侧载 App ID，纯离线运行。内置「屏幕内容记账」（2 步免截图，零 OCR 误差）与「文字识别记账」（3 步截屏流）两种方案，可自由对比选择。")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                }
                .padding(.vertical, 4)
            }

            Section("方案一（新推荐）：2 步免截图「屏幕内容记账」") {
                stepRow(number: "1", title: "添加「获取屏幕上的内容」→ 选「文字」", detail: "在苹果「快捷指令」点「+」搜索「获取屏幕上的内容」（繁体为「取得螢幕上的內容」），类型选「文字」，范围保持「全部可见」。直接读取界面文字，免截屏、零 OCR 符号误差。")
                stepRow(number: "2", title: "添加「轻记账 → 屏幕内容记账」", detail: "自动整包承接上一步的全部可见文本，智能过滤底部广告、验算原价与优惠券锁定实付金额、自动匹配分类与花呗/支付宝/微信账户，并弹出校对页；备注默认留空，可点「✨ 候选」一键选填商户。")
                stepRow(number: "3", title: "绑定操作按钮或轻点手机背面", detail: "在 iPhone「设置 → 操作按钮」或「辅助功能 → 触控 → 轻点背面」绑定即可，付完款按一下 1 秒核对保存。")
            }

            Section("方案二（增强版）：3 步截屏「文字识别记账」") {
                stepRow(number: "1", title: "添加「截屏」→「从图像提取文本」", detail: "先添加系统操作「截屏」（繁体「拍摄屏幕快照」），再接「从图像提取文本」，兼容所有老版本系统与图片画面。")
                stepRow(number: "2", title: "添加「轻记账 → 文字识别记账」", detail: "同样享受全新解析引擎：自动兼容 OCR 符号误识别（如 · 7.60）、过滤优惠券与广告、自动选账户并提供备注候选按钮。")
            }

            Section("备选玩法：后台直接记一笔") {
                stepRow(number: "1", title: "添加「轻记账 → 快捷记一笔」", detail: "把金额设为「每次运行时询问」，可不切出当前页面直接在顶部弹窗后台入账。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(currentTheme.effectivePageBackground(style: themeStyle))
        .navigationTitle("快捷指令自动化")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.weight(.bold))
                .frame(width: 22, height: 22)
                .background(themeAccent.opacity(0.15), in: Circle())
                .foregroundStyle(themeAccent)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Budget Editor Sheet

struct BudgetEditorSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    @State private var budgetText: String = ""
    private let presets: [Double] = [2000, 3000, 5000, 8000, 10000]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("¥")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Color.secondary)
                        TextField("输入月度预算金额（0为关闭）", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                    }
                } header: {
                    Text("月度总预算")
                } footer: {
                    Text("开启后将在首页实时显示预算进度、日均可用额度以及超支提醒。")
                }

                Section("快捷选择") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(presets, id: \.self) { amount in
                                Button("¥\(Int(amount))") {
                                    budgetText = "\(Int(amount))"
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    if store.monthlyBudget > 0 {
                        Button("关闭预算提醒", role: .destructive) {
                            store.setMonthlyBudget(0)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("设置月度预算")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let cleaned = budgetText.trimmingCharacters(in: .whitespacesAndNewlines)
                        let value = Double(cleaned) ?? 0
                        store.setMonthlyBudget(value)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                if store.monthlyBudget > 0 {
                    budgetText = Formatters.plainAmount(store.monthlyBudget)
                }
            }
        }
    }
}
