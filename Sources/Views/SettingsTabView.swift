import SwiftUI
import UniformTypeIdentifiers

struct SettingsTabView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("appearanceMode") private var appearanceModeRaw: String = AppearanceMode.system.rawValue

    @State private var showBudgetSheet = false
    @State private var showExporter = false
    @State private var exportDocument = TextExportDocument(text: "")
    @State private var exportContentType: UTType = .commaSeparatedText
    @State private var exportFilename = "qingjizhang.csv"

    @State private var showImporter = false
    @State private var pendingImportData: Data?
    @State private var showImportModeDialog = false

    @State private var showClearConfirm = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    var body: some View {
        NavigationStack {
            List {
                // Budget & Categories
                Section("账本配置") {
                    Button {
                        showBudgetSheet = true
                    } label: {
                        HStack {
                            Label("月度预算", systemImage: "chart.bar.doc.horizontal")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(store.monthlyBudget > 0 ? Formatters.currency(store.monthlyBudget) : "未设置")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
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
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // Data Backup & Export
                Section {
                    Button {
                        let dateTag = Formatters.filenameDateFormatter.string(from: Date())
                        exportDocument = TextExportDocument(text: store.generateCSV())
                        exportContentType = .commaSeparatedText
                        exportFilename = "轻记账_\(dateTag).csv"
                        showExporter = true
                    } label: {
                        Label("导出 CSV 表格", systemImage: "tablecells")
                    }

                    Button {
                        let dateTag = Formatters.filenameDateFormatter.string(from: Date())
                        exportDocument = TextExportDocument(text: store.generateBackupJSON())
                        exportContentType = .json
                        exportFilename = "轻记账备份_\(dateTag).json"
                        showExporter = true
                    } label: {
                        Label("导出 JSON 完整备份", systemImage: "arrow.up.doc")
                    }

                    Button {
                        showImporter = true
                    } label: {
                        Label("从 JSON 备份恢复", systemImage: "arrow.down.doc")
                    }
                } header: {
                    Text("数据备份与导出")
                } footer: {
                    Text("所有数据均保存在本机，建议定期导出 JSON 备份以防重装或换机丢失数据。CSV 可直接用 Excel 或 Numbers 打开。")
                }

                // Appearance
                Section("外观") {
                    Picker("外观模式", selection: $appearanceModeRaw) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Danger Zone
                Section("数据统计与清理") {
                    HStack {
                        Text("累计记录")
                        Spacer()
                        Text("\(store.transactions.count) 笔")
                            .foregroundStyle(.secondary)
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
                        Text("轻记账 v1.0.0")
                            .foregroundStyle(.secondary)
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
                            .foregroundStyle(.secondary)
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
                                .foregroundStyle(.secondary)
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
                                            .strokeBorder(.white, lineWidth: 2.5)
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
                                        .foregroundStyle(isSelected ? .white : .primary)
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
