import SwiftUI
import UIKit

struct CategoriesTabView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue

    enum TimeScope: String, CaseIterable, Identifiable {
        case currentMonth = "本月"
        case allTime = "全部"
        var id: String { rawValue }
    }

    enum SortMode: String, CaseIterable, Identifiable {
        case byAmount = "按金额排行"
        case customOrder = "自定义顺序"
        var id: String { rawValue }
    }

    struct CategorySummary: Identifiable {
        let category: Category
        let amount: Double
        let count: Int
        let ratio: Double
        let monthExpense: Double
        var id: String { category.id }
    }

    @State private var selectedType: TransactionType = .expense
    @State private var timeScope: TimeScope = .currentMonth
    @State private var sortMode: SortMode = .byAmount
    @State private var isReordering: Bool = false
    @State private var showHiddenSection: Bool = false

    @State private var showAddCategorySheet: Bool = false
    @State private var editingCategory: Category?
    @State private var inspectingCategory: Category?
    @State private var quickAddCategory: Category?

    private var themeAccent: Color {
        (ThemeColorOption(rawValue: themeColorRaw) ?? .blue).color
    }

    private var scopedTransactions: [Transaction] {
        let base: [Transaction]
        switch timeScope {
        case .currentMonth:
            base = store.transactions(inMonth: Date())
        case .allTime:
            base = store.transactions
        }
        return base.filter { $0.type == selectedType }
    }

    private var currentMonthExpenses: [Transaction] {
        store.transactions(inMonth: Date()).filter { $0.type == .expense }
    }

    private var totalAmount: Double {
        scopedTransactions.reduce(0) { $0 + $1.amount }
    }

    private var visibleCategories: [Category] {
        store.visibleCategories(for: selectedType)
    }

    private var hiddenCategories: [Category] {
        store.hiddenCategories(for: selectedType)
    }

    private var summaries: [CategorySummary] {
        let grouped = Dictionary(grouping: scopedTransactions) { $0.categoryId }
        let monthGrouped = Dictionary(grouping: currentMonthExpenses) { $0.categoryId }

        let list = visibleCategories.map { cat -> CategorySummary in
            let items = grouped[cat.id] ?? []
            let sum = items.reduce(0) { $0 + $1.amount }
            let ratio = totalAmount > 0 ? (sum / totalAmount) : 0
            let monthSpent = (monthGrouped[cat.id] ?? []).reduce(0) { $0 + $1.amount }
            return CategorySummary(
                category: cat,
                amount: sum,
                count: items.count,
                ratio: ratio,
                monthExpense: monthSpent
            )
        }

        switch sortMode {
        case .byAmount:
            return list.sorted { lhs, rhs in
                if lhs.amount != rhs.amount {
                    return lhs.amount > rhs.amount
                }
                return lhs.count > rhs.count
            }
        case .customOrder:
            return list
        }
    }

    var body: some View {
        NavigationStack {
            List {
                // Header Filter & Sort Controls
                Section {
                    controlsCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                // Visible Categories List
                Section {
                    ForEach(summaries) { item in
                        categoryRow(item)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if !isReordering {
                                    inspectingCategory = item.category
                                }
                            }
                            .contextMenu {
                                Button {
                                    quickAddCategory = item.category
                                } label: {
                                    Label("记一笔\(item.category.name)", systemImage: "plus.circle")
                                }
                                Button {
                                    editingCategory = item.category
                                } label: {
                                    Label("编辑分类", systemImage: "pencil")
                                }
                                if visibleCategories.count > 1 {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            store.toggleCategoryHidden(id: item.category.id)
                                        }
                                    } label: {
                                        Label("隐藏分类", systemImage: "eye.slash")
                                    }
                                }
                                if item.category.isCustom {
                                    Button(role: .destructive) {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            store.deleteCategory(id: item.category.id)
                                        }
                                    } label: {
                                        Label("删除分类", systemImage: "trash")
                                    }
                                }
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if item.category.isCustom {
                                    Button(role: .destructive) {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            store.deleteCategory(id: item.category.id)
                                        }
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                } else if visibleCategories.count > 1 {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            store.toggleCategoryHidden(id: item.category.id)
                                        }
                                    } label: {
                                        Label("隐藏", systemImage: "eye.slash")
                                    }
                                    .tint(Color.gray)
                                }

                                Button {
                                    editingCategory = item.category
                                } label: {
                                    Label("编辑", systemImage: "pencil")
                                }
                                .tint(themeAccent)
                            }
                    }
                    .onMove(perform: sortMode == .customOrder ? handleMove : nil)
                } header: {
                    HStack {
                        Text(sortMode == .byAmount ? "\(timeScope.rawValue)\(selectedType.title)排行" : "全部\(selectedType.title)分类（同步记账页顺序）")
                            .font(.caption.weight(.medium))
                        Spacer()
                        if totalAmount > 0 {
                            Text("共 \(Formatters.currency(totalAmount))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    .textCase(nil)
                } footer: {
                    if sortMode == .customOrder {
                        Text("点击右上角「调序」可拖拽调整分类顺序，记账页分类网格将同步更新；长按或左滑任意分类可编辑或隐藏。")
                    } else {
                        Text("点击分类可查看明细或快速记一笔；长按或左滑可编辑名称、图标、颜色或隐藏不常用分类。")
                    }
                }

                // Hidden Categories Collapsible Section (only when any category is hidden)
                if !hiddenCategories.isEmpty {
                    Section {
                        DisclosureGroup(isExpanded: $showHiddenSection) {
                            ForEach(hiddenCategories) { cat in
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(cat.color.opacity(0.12))
                                            .frame(width: 34, height: 34)
                                        Image(systemName: cat.icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(cat.color.opacity(0.75))
                                    }

                                    Text(cat.name)
                                        .font(.subheadline)
                                        .foregroundStyle(Color.secondary)

                                    Spacer()

                                    Button("恢复") {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            store.toggleCategoryHidden(id: cat.id)
                                        }
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(themeAccent)
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "eye.slash")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                                Text("已隐藏分类（\(hiddenCategories.count)）")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.editMode, .constant(isReordering ? .active : .inactive))
            .navigationTitle("分类")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if sortMode == .customOrder {
                        Button(isReordering ? "完成" : "调序") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isReordering.toggle()
                            }
                        }
                        .font(.subheadline.weight(isReordering ? .semibold : .regular))
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddCategorySheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("新增分类")
                }
            }
            .onChange(of: sortMode) { newMode in
                if newMode != .customOrder && isReordering {
                    isReordering = false
                }
            }
            .sheet(isPresented: $showAddCategorySheet) {
                CategoryEditorSheet(initialType: selectedType, editingCategory: nil)
                    .environmentObject(store)
            }
            .sheet(item: $editingCategory) { cat in
                CategoryEditorSheet(initialType: cat.type, editingCategory: cat)
                    .environmentObject(store)
            }
            .sheet(item: $inspectingCategory) { cat in
                CategoryTransactionsSheet(
                    category: cat,
                    timeScope: timeScope,
                    onEditCategory: {
                        inspectingCategory = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            editingCategory = cat
                        }
                    },
                    onQuickAdd: {
                        inspectingCategory = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            quickAddCategory = cat
                        }
                    }
                )
                .environmentObject(store)
            }
            .sheet(item: $quickAddCategory) { cat in
                AddTransactionSheet(initialType: cat.type, initialCategoryId: cat.id)
                    .environmentObject(store)
            }
        }
    }

    // MARK: - Subviews

    private var controlsCard: some View {
        VStack(spacing: 12) {
            Picker("类型", selection: $selectedType) {
                ForEach(TransactionType.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                // Scope toggle
                HStack(spacing: 4) {
                    ForEach(TimeScope.allCases) { scope in
                        let active = timeScope == scope
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                timeScope = scope
                            }
                        } label: {
                            Text(scope.rawValue)
                                .font(.caption.weight(active ? .semibold : .regular))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    active ? themeAccent.opacity(0.16) : Color(.tertiarySystemFill),
                                    in: Capsule()
                                )
                                .foregroundStyle(active ? themeAccent : Color.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                // One-tap sort switch
                Button {
                    let gen = UIImpactFeedbackGenerator(style: .light)
                    gen.impactOccurred()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        sortMode = (sortMode == .byAmount) ? .customOrder : .byAmount
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: sortMode == .byAmount ? "arrow.up.arrow.down" : "line.3.horizontal")
                            .font(.caption2.weight(.semibold))
                        Text(sortMode.rawValue)
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                    .foregroundStyle(Color.primary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func categoryRow(_ item: CategorySummary) -> some View {
        let cat = item.category
        let hasBudget = cat.type == .expense && cat.monthlyBudget > 0 && timeScope == .currentMonth

        return VStack(spacing: 8) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(cat.color.opacity(0.15))
                        .frame(width: 40, height: 40)
                    Image(systemName: cat.icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(cat.color)
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(cat.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.primary)

                        if cat.isCustom {
                            Text("自定义")
                                .font(.caption2)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                                .foregroundStyle(Color.secondary)
                        }

                        if item.count > 0 {
                            Text("\(item.count)笔")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }
                    }

                    if item.amount > 0 {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color(.tertiarySystemFill))
                                    .frame(height: 5)
                                Capsule()
                                    .fill(cat.color)
                                    .frame(width: max(6, geo.size.width * item.ratio), height: 5)
                            }
                        }
                        .frame(height: 5)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(Formatters.currency(item.amount))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(
                            item.amount == 0
                            ? Color.secondary
                            : (cat.type == .income ? Color.green : Color.primary)
                        )

                    if item.amount > 0 {
                        Text(String(format: "%.1f%%", item.ratio * 100))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    } else {
                        Text("暂无记录")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary.opacity(0.75))
                    }
                }
            }

            // Only shown quietly if the user explicitly configured a per-category monthly budget
            if hasBudget {
                let bRatio = item.monthExpense / cat.monthlyBudget
                let clamped = min(max(bRatio, 0), 1)
                let isOver = bRatio > 1.0
                let isWarn = bRatio >= 0.8 && !isOver
                let bColor: Color = isOver ? Color.red : (isWarn ? Color.orange : themeAccent)
                let remaining = cat.monthlyBudget - item.monthExpense

                VStack(spacing: 4) {
                    HStack {
                        Text("月预算 \(Formatters.currency(cat.monthlyBudget))")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                            .monospacedDigit()
                        Spacer()
                        Text(isOver ? "已超支 \(Formatters.currency(abs(remaining)))" : "剩余 \(Formatters.currency(remaining))")
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(isOver ? Color.red : (isWarn ? Color.orange : Color.secondary))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color(.tertiarySystemFill))
                                .frame(height: 4)
                            Capsule()
                                .fill(bColor)
                                .frame(width: geo.size.width * clamped, height: 4)
                        }
                    }
                    .frame(height: 4)
                }
                .padding(.leading, 52)
            }
        }
        .padding(.vertical, 3)
    }

    private func handleMove(from source: IndexSet, to destination: Int) {
        store.moveVisibleCategories(for: selectedType, from: source, to: destination)
    }
}

// MARK: - Category Transactions Detail Sheet

struct CategoryTransactionsSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let category: Category
    let timeScope: CategoriesTabView.TimeScope
    let onEditCategory: () -> Void
    let onQuickAdd: () -> Void

    @State private var editingTransaction: Transaction?

    private var liveCategory: Category {
        store.category(for: category.id, type: category.type)
    }

    private var transactions: [Transaction] {
        let base = (timeScope == .currentMonth) ? store.transactions(inMonth: Date()) : store.transactions
        return base
            .filter { $0.categoryId == category.id && $0.type == category.type }
            .sorted { $0.date > $1.date }
    }

    private var total: Double {
        transactions.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(liveCategory.color.opacity(0.16))
                                .frame(width: 44, height: 44)
                            Image(systemName: liveCategory.icon)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(liveCategory.color)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(timeScope.rawValue) · \(liveCategory.name)")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                            Text(Formatters.currency(total))
                                .font(.title2.weight(.bold))
                                .monospacedDigit()
                        }

                        Spacer()

                        Button {
                            onQuickAdd()
                        } label: {
                            Label("记一笔", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(liveCategory.color, in: Capsule())
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }

                Section("账单明细（\(transactions.count) 笔）") {
                    if transactions.isEmpty {
                        EmptyStateView(
                            title: "暂无\(liveCategory.name)记录",
                            systemImage: liveCategory.icon,
                            description: "点上方「记一笔」即可快速添加此分类账单"
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(transactions) { tx in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(tx.note.isEmpty ? liveCategory.name : tx.note)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(Color.primary)
                                    Text("\(Formatters.shortDateFormatter.string(from: tx.date)) \(Formatters.timeFormatter.string(from: tx.date))")
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                                Spacer()
                                Text(Formatters.signedCurrency(tx.amount, type: tx.type))
                                    .font(.body.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(tx.type == .expense ? Color.primary : Color.green)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                editingTransaction = tx
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    store.deleteTransaction(id: tx.id)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(liveCategory.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("编辑分类") {
                        onEditCategory()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(item: $editingTransaction) { tx in
                AddTransactionSheet(editingTransaction: tx)
                    .environmentObject(store)
            }
        }
    }
}

// MARK: - Unified Add / Edit Category Sheet (with subtle optional category budget)

struct CategoryEditorSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let initialType: TransactionType
    let editingCategory: Category?

    @State private var name = ""
    @State private var type: TransactionType = .expense
    @State private var selectedIcon = "star.fill"
    @State private var selectedColorHex = "2563EB"
    @State private var budgetText = ""

    private var isEditing: Bool { editingCategory != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    if !isEditing {
                        Picker("类型", selection: $type) {
                            ForEach(TransactionType.allCases) { item in
                                Text(item.title).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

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

                // Quiet optional per-category budget (only inside editor, zero clutter on main screen)
                if type == .expense {
                    Section {
                        HStack {
                            Text("¥")
                                .foregroundStyle(Color.secondary)
                            TextField("选填，留空则不启用", text: $budgetText)
                                .keyboardType(.decimalPad)
                                .monospacedDigit()
                        }
                    } header: {
                        Text("月度分类预算（选填）")
                    } footer: {
                        Text("仅在填写大于 0 的金额后，才会在分类页展示该分类的月度预算进度。")
                    }
                }
            }
            .navigationTitle(isEditing ? "编辑分类" : "新增分类")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "保存" : "添加") {
                        let parsedBudget = max(0, Double(budgetText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0)
                        if var existing = editingCategory {
                            existing.name = name
                            existing.icon = selectedIcon
                            existing.colorHex = selectedColorHex
                            existing.monthlyBudget = (existing.type == .expense) ? parsedBudget : 0
                            store.updateCategory(existing)
                        } else {
                            store.addCategory(
                                name: name,
                                icon: selectedIcon,
                                colorHex: selectedColorHex,
                                type: type,
                                monthlyBudget: (type == .expense) ? parsedBudget : 0
                            )
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let cat = editingCategory {
                    type = cat.type
                    name = cat.name
                    selectedIcon = cat.icon
                    selectedColorHex = cat.colorHex
                    budgetText = cat.monthlyBudget > 0 ? Formatters.plainAmount(cat.monthlyBudget) : ""
                } else {
                    type = initialType
                }
            }
        }
    }
}
