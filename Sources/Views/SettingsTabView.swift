import SwiftUI
import UniformTypeIdentifiers

struct SettingsTabView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("appearanceMode") private var appearanceModeRaw: String = AppearanceMode.system.rawValue
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("backupReminderDays") private var backupReminderDays: Int = BackupReminderInterval.biweekly.rawValue

    @State private var showBudgetSheet = false
    @State private var showExporter = false
    @State private var exportDocument = TextExportDocument(text: "")
    @State private var exportContentType: UTType = .commaSeparatedText
    @State private var exportFilename = "qingjizhang.csv"
    @State private var isExportingJSONBackup = false

    @State private var showImporter = false
    @State private var pendingImportData: Data?
    @State private var showImportModeDialog = false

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
        return "尚未导出过 JSON 备份"
    }

    var body: some View {
        NavigationStack {
            List {
                // Backup Reminder Alert Card
                if needsBackup {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.shield.fill")
                                    .font(.title3)
                                    .foregroundStyle(Color.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("建议立即导出 JSON 备份")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.primary)
                                    Text(lastBackupSubtitle)
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                            }

                            Button {
                                triggerJSONBackupExport()
                            } label: {
                                Text("立即备份到「文件」")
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

                // Budget, Recurring & Categories
                Section("账本配置") {
                    Button {
                        showBudgetSheet = true
                    } label: {
                        HStack {
                            Label("月度预算", systemImage: "chart.bar.doc.horizontal")
                                .foregroundStyle(Color.primary)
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

                    NavigationLink {
                        CategoryManagerView()
                            .environmentObject(store)
                    } label: {
                        HStack {
                            Label("分类管理", systemImage: "square.grid.2x2")
                            Spacer()
                            Text("\(store.categories.count) 个")
                                .foregroundStyle(Color.secondary)
                        }
                    }

                    NavigationLink {
                        ShortcutsGuideView()
                    } label: {
                        Label("快捷指令自动化", systemImage: "bolt.circle")
                    }
                }

                // Data Backup & Export
                Section {
                    Button {
                        let dateTag = Formatters.filenameDateFormatter.string(from: Date())
                        exportDocument = TextExportDocument(text: store.generateCSV())
                        exportContentType = .commaSeparatedText
                        exportFilename = "轻记账_\(dateTag).csv"
                        isExportingJSONBackup = false
                        showExporter = true
                    } label: {
                        Label("导出 CSV 表格", systemImage: "tablecells")
                    }

                    Button {
                        triggerJSONBackupExport()
                    } label: {
                        HStack {
                            Label("导出 JSON 完整备份", systemImage: "arrow.up.doc")
                            Spacer()
                            if needsBackup {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 8, height: 8)
                            }
                        }
                    }

                    Button {
                        showImporter = true
                    } label: {
                        Label("从 JSON 备份恢复", systemImage: "arrow.down.doc")
                    }

                    Picker(selection: $backupReminderDays) {
                        ForEach(BackupReminderInterval.allCases) { interval in
                            Text(interval.title).tag(interval.rawValue)
                        }
                    } label: {
                        Label("定期备份提醒", systemImage: "bell.badge")
                    }
                } header: {
                    Text("数据备份与导出")
                } footer: {
                    Text("上次备份：\(lastBackupSubtitle)。所有数据保存在本机，建议定期导出 JSON 备份以防重装丢数据。")
                }

                // Appearance & Theme Color
                Section("外观与主题") {
                    Picker("外观模式", selection: $appearanceModeRaw) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("主题强调色")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)

                        HStack(spacing: 0) {
                            ForEach(ThemeColorOption.allCases) { option in
                                let isSelected = themeColorRaw == option.rawValue
                                Button {
                                    themeColorRaw = option.rawValue
                                } label: {
                                    VStack(spacing: 5) {
                                        ZStack {
                                            Circle()
                                                .fill(Color(hex: option.swatchHex))
                                                .frame(width: 32, height: 32)
                                            if isSelected {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(Color.white)
                                            }
                                        }
                                        Text(option.title)
                                            .font(.caption2)
                                            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Danger Zone
                Section("数据统计与清理") {
                    HStack {
                        Text("累计记录")
                        Spacer()
                        Text("\(store.transactions.count) 笔")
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

                // About
                Section("关于") {
                    HStack {
                        Text("应用版本")
                        Spacer()
                        Text("轻记账 v1.1.0")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showBudgetSheet) {
                BudgetEditorSheet()
                    .environmentObject(store)
                    .presentationDetents([.medium])
            }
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
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessed { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        pendingImportData = try Data(contentsOf: url)
                        showImportModeDialog = true
                    } catch {
                        showInfoAlert(title: "读取失败", message: "无法读取所选备份文件：\(error.localizedDescription)")
                    }
                case .failure(let error):
                    showInfoAlert(title: "选择失败", message: error.localizedDescription)
                }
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
                Text("此操作会删除全部 \(store.transactions.count) 笔记录且无法恢复，建议先导出 JSON 备份。")
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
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

    private func performImport(replace: Bool) {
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

// MARK: - Recurring Rules Manager

struct RecurringRulesView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var showAddSheet = false
    @State private var toastMessage: String?

    var body: some View {
        List {
            if store.recurringRules.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("暂无周期账单", systemImage: "arrow.triangle.2.circlepath")
                    } description: {
                        Text("添加房租、话费、会员订阅或每月工资后，到期打开 App 会自动为你入账。")
                    }
                    .padding(.vertical, 24)
                }
            } else {
                Section {
                    ForEach(store.recurringRules) { rule in
                        let cat = store.category(for: rule.categoryId, type: rule.type)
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
                                Text("\(rule.scheduleDescription) · \(cat.name)")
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
        .navigationTitle("周期固定账单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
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
    @State private var frequency: RecurringFrequency = .monthly
    @State private var dayOfPeriod: Int = 1

    private var availableCategories: [Category] {
        store.categories(for: type)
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

                    TextField("名称（如：房租、话费、iCloud、工资）", text: $title)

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
            .onChange(of: type) { _, newType in
                categoryId = store.categories(for: newType).first?.id ?? (newType == .expense ? "exp_other" : "inc_other")
            }
            .onChange(of: frequency) { _, newFreq in
                dayOfPeriod = (newFreq == .monthly) ? 1 : 2
            }
        }
    }
}

// MARK: - Shortcuts Guide

struct ShortcutsGuideView: View {
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue

    private var themeAccent: Color {
        (ThemeColorOption(rawValue: themeColorRaw) ?? .blue).color
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("已内置 2 个系统快捷指令")
                        .font(.headline)
                    Text("无需额外插件、不额外占用 SideStore App ID，纯离线运行。支持「截图识别记账（弹窗校对）」和「快捷记一笔（后台直记）」。")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                }
                .padding(.vertical, 4)
            }

            Section("推荐玩法：支付成功页面一键截图记账") {
                stepRow(number: "1", title: "打开苹果「快捷指令」App 新建指令", detail: "点右上角「+」，先搜索添加系统自带的「截屏」。")
                stepRow(number: "2", title: "添加「轻记账 → 截图识别记账」", detail: "将它的「支付截图」参数连到上一步的「截屏」（通常会自动连好）。")
                stepRow(number: "3", title: "绑定操作按钮或轻点手机背面", detail: "以后微信/支付宝付完款，按一下即可自动截屏 → 本地 OCR 提取金额与商户 → 弹出轻记账确认页，核对修改后点「保存」！")
            }

            Section("备选玩法：后台直接记一笔") {
                stepRow(number: "1", title: "添加「轻记账 → 快捷记一笔」", detail: "把金额设为「每次运行时询问」，可不切出当前页面直接在顶部弹窗入账。")
            }
        }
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

// MARK: - Category Manager

struct CategoryManagerView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var selectedType: TransactionType = .expense
    @State private var showAddSheet = false

    private var list: [Category] {
        store.categories(for: selectedType)
    }

    var body: some View {
        List {
            Section {
                Picker("类型", selection: $selectedType) {
                    ForEach(TransactionType.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                ForEach(list) { cat in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(cat.color.opacity(0.15))
                                .frame(width: 34, height: 34)
                            Image(systemName: cat.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(cat.color)
                        }
                        Text(cat.name)
                            .font(.body)
                        Spacer()
                        if cat.isCustom {
                            Text("自定义")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        if cat.isCustom {
                            Button(role: .destructive) {
                                store.deleteCategory(id: cat.id)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            } footer: {
                Text("自定义分类可左滑删除，关联的历史账单将自动归入「其他」。")
            }
        }
        .navigationTitle("分类管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddCategorySheet(initialType: selectedType)
                .environmentObject(store)
        }
    }
}

struct AddCategorySheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let initialType: TransactionType

    @State private var name = ""
    @State private var type: TransactionType = .expense
    @State private var selectedIcon = "star.fill"
    @State private var selectedColorHex = "2563EB"

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    Picker("类型", selection: $type) {
                        ForEach(TransactionType.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField("分类名称（如：宠物、咖啡）", text: $name)
                }

                Section("颜色") {
                    let cols = Array(repeating: GridItem(.flexible()), count: 7)
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(Category.selectableColors, id: \.self) { hex in
                            Button {
                                selectedColorHex = hex
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 30, height: 30)
                                    if selectedColorHex == hex {
                                        Circle()
                                            .strokeBorder(Color.white, lineWidth: 2.5)
                                            .frame(width: 24, height: 24)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("图标") {
                    let cols = Array(repeating: GridItem(.flexible()), count: 6)
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(Category.selectableIcons, id: \.self) { icon in
                            let isSelected = selectedIcon == icon
                            Button {
                                selectedIcon = icon
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? Color(hex: selectedColorHex) : Color(.secondarySystemFill))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: icon)
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle("新增分类")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        store.addCategory(
                            name: name,
                            icon: selectedIcon,
                            colorHex: selectedColorHex,
                            type: type
                        )
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                type = initialType
            }
        }
    }
}
