import SwiftUI
import Charts

struct StatisticsTabView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue

    enum StatsPageMode: String, CaseIterable, Identifiable {
        case charts = "图表"
        case categories = "分类"
        var id: String { rawValue }
    }

    enum PeriodScope: String, CaseIterable, Identifiable {
        case month = "按月"
        case year = "按年"
        var id: String { rawValue }
    }

    struct CategoryStat: Identifiable {
        let category: Category
        let amount: Double
        let count: Int
        let ratio: Double
        var id: String { category.id }
    }

    struct TrendPoint: Identifiable {
        let index: Int
        let label: String
        let amount: Double
        var id: Int { index }
    }

    @State private var pageMode: StatsPageMode = .charts
    @State private var scope: PeriodScope = .month
    @State private var selectedType: TransactionType = .expense
    @State private var selectedDate: Date = Date()
    @State private var drilldownCategory: Category?
    @State private var drilldownTag: String?
    @State private var editingTransaction: Transaction?
    @State private var showAddCategorySheet: Bool = false
    @State private var isReorderingCategories: Bool = false
    @State private var canReorderCategories: Bool = false

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var isImmersive: Bool {
        themeStyle == .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var themeAccent: Color {
        currentTheme.color
    }

    private var pageBg: Color {
        currentTheme.effectivePageBackground(style: themeStyle)
    }

    private var allPeriodTransactions: [Transaction] {
        switch scope {
        case .month:
            return store.transactions(inMonth: selectedDate)
        case .year:
            let year = Calendar.current.component(.year, from: selectedDate)
            return store.transactions(inYear: year)
        }
    }

    private var scopedTransactions: [Transaction] {
        allPeriodTransactions.filter { $0.type == selectedType }
    }

    private var periodTotalExpense: Double {
        store.total(for: .expense, in: allPeriodTransactions)
    }

    private var periodTotalIncome: Double {
        store.total(for: .income, in: allPeriodTransactions)
    }

    private var periodTagStats: [LedgerStore.TagStat] {
        store.tagStats(in: allPeriodTransactions)
    }

    private var previousPeriodTotal: Double {
        let cal = Calendar.current
        let component: Calendar.Component = (scope == .month) ? .month : .year
        guard let prevDate = cal.date(byAdding: component, value: -1, to: selectedDate) else { return 0 }
        return transactionsFor(date: prevDate, scope: scope, type: selectedType)
            .reduce(0) { $0 + $1.netAmount }
    }

    private func transactionsFor(date: Date, scope: PeriodScope, type: TransactionType) -> [Transaction] {
        let base: [Transaction]
        switch scope {
        case .month:
            base = store.transactions(inMonth: date)
        case .year:
            let year = Calendar.current.component(.year, from: date)
            base = store.transactions(inYear: year)
        }
        return base.filter { $0.type == type }
    }

    private var totalAmount: Double {
        scopedTransactions.reduce(0) { $0 + $1.netAmount }
    }

    private var topTransactions: [Transaction] {
        Array(scopedTransactions.filter { $0.netAmount > 0 }.sorted { $0.netAmount > $1.netAmount }.prefix(5))
    }

    private var averageAmount: Double {
        guard totalAmount > 0 else { return 0 }
        let cal = Calendar.current
        switch scope {
        case .month:
            let days: Int
            if cal.isDate(selectedDate, equalTo: Date(), toGranularity: .month) {
                days = max(1, cal.component(.day, from: Date()))
            } else {
                days = cal.range(of: .day, in: .month, for: selectedDate)?.count ?? 30
            }
            return totalAmount / Double(days)
        case .year:
            let nowYear = cal.component(.year, from: Date())
            let selYear = cal.component(.year, from: selectedDate)
            let months = (selYear == nowYear) ? max(1, cal.component(.month, from: Date())) : 12
            return totalAmount / Double(months)
        }
    }

    private var categoryStats: [CategoryStat] {
        guard totalAmount > 0 else { return [] }
        let grouped = Dictionary(grouping: scopedTransactions) { $0.categoryId }
        return grouped.compactMap { catId, items in
            let sum = items.reduce(0) { $0 + $1.netAmount }
            guard sum > 0 else { return nil }
            let cat = store.category(for: catId, type: selectedType)
            return CategoryStat(
                category: cat,
                amount: sum,
                count: items.count,
                ratio: sum / totalAmount
            )
        }
        .sorted { $0.amount > $1.amount }
    }

    private var trendPoints: [TrendPoint] {
        let cal = Calendar.current
        switch scope {
        case .month:
            let dayCount = cal.range(of: .day, in: .month, for: selectedDate)?.count ?? 30
            var totals = Array(repeating: 0.0, count: dayCount + 1)
            for tx in scopedTransactions {
                let d = cal.component(.day, from: tx.date)
                if d >= 1 && d <= dayCount {
                    totals[d] += tx.netAmount
                }
            }
            return (1...dayCount).map { day in
                TrendPoint(index: day, label: "\(day)日", amount: totals[day])
            }
        case .year:
            var totals = Array(repeating: 0.0, count: 13)
            for tx in scopedTransactions {
                let m = cal.component(.month, from: tx.date)
                if m >= 1 && m <= 12 {
                    totals[m] += tx.netAmount
                }
            }
            return (1...12).map { month in
                TrendPoint(index: month, label: "\(month)月", amount: totals[month])
            }
        }
    }

    private var periodTitle: String {
        switch scope {
        case .month:
            return Formatters.monthFormatter.string(from: selectedDate)
        case .year:
            let year = Calendar.current.component(.year, from: selectedDate)
            return "\(year)年"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                chartsScrollView
                    .opacity(pageMode == .charts ? 1 : 0)
                    .allowsHitTesting(pageMode == .charts)
                    .zIndex(pageMode == .charts ? 1 : 0)

                CategoriesTabView(
                    showAddCategorySheet: $showAddCategorySheet,
                    isReordering: $isReorderingCategories,
                    canReorder: $canReorderCategories
                )
                .environmentObject(store)
                .opacity(pageMode == .categories ? 1 : 0)
                .allowsHitTesting(pageMode == .categories)
                .zIndex(pageMode == .categories ? 1 : 0)
            }
            .animation(nil, value: pageMode)
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if pageMode == .categories && canReorderCategories {
                        Button(isReorderingCategories ? "完成" : "调序") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isReorderingCategories.toggle()
                            }
                        }
                        .font(.subheadline.weight(isReorderingCategories ? .semibold : .regular))
                    }
                }

                ToolbarItem(placement: .principal) {
                    Picker("视图", selection: $pageMode) {
                        ForEach(StatsPageMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    if pageMode == .categories {
                        Button {
                            showAddCategorySheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.body.weight(.semibold))
                        }
                        .accessibilityLabel("新增分类")
                    }
                }
            }
            .onChange(of: pageMode) { newMode in
                if newMode != .categories && isReorderingCategories {
                    isReorderingCategories = false
                }
            }
            .sheet(item: $drilldownCategory) { cat in
                CategoryDetailSheet(
                    category: cat,
                    periodTitle: periodTitle,
                    transactions: scopedTransactions.filter { $0.categoryId == cat.id }
                )
                .environmentObject(store)
            }
            .sheet(isPresented: Binding(
                get: { drilldownTag != nil },
                set: { if !$0 { drilldownTag = nil } }
            )) {
                if let tag = drilldownTag {
                    TagTransactionsSheet(
                        tag: tag,
                        periodTitle: periodTitle,
                        transactions: allPeriodTransactions.filter { $0.tags.contains(tag) }
                    )
                    .environmentObject(store)
                }
            }
            .sheet(item: $editingTransaction) { tx in
                AddTransactionSheet(editingTransaction: tx)
                    .environmentObject(store)
            }
        }
    }

    private var showYearlyHero: Bool {
        scope == .year && !allPeriodTransactions.isEmpty
    }

    private var chartsScrollView: some View {
        ScrollView {
            VStack(spacing: 16) {
                controlsCard

                if showYearlyHero {
                    yearlyBalanceCard
                }

                overviewCard

                if scopedTransactions.isEmpty {
                    EmptyStateView(
                        title: "暂无统计数据",
                        systemImage: "chart.pie",
                        description: "该时间段内还没有\(selectedType.title)记录"
                    )
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    donutChartCard
                    trendChartCard
                    rankingCard
                    if !topTransactions.isEmpty {
                        topTransactionsCard
                    }
                }

                if !periodTagStats.isEmpty {
                    tagSummaryCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(pageBg)
    }

    @ViewBuilder
    private var yearlyBalanceCard: some View {
        let netBalance = periodTotalIncome - periodTotalExpense
        let savingsRate = periodTotalIncome > 0 ? max(0, (netBalance / periodTotalIncome) * 100) : nil
        if isImmersive {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("\(periodTitle)收支总览")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(currentTheme.heroPrimaryText)
                    Spacer()
                    if let rate = savingsRate, netBalance > 0 {
                        Text(String(format: "结余率 %.1f%%", rate))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(currentTheme.heroSubtleSurface, in: Capsule())
                            .foregroundStyle(currentTheme.heroPrimaryText)
                    }
                }

                HStack(spacing: 0) {
                    heroStatMetric(title: "全年支出", value: Formatters.currency(periodTotalExpense), valueColor: currentTheme.heroPrimaryText)
                    Rectangle().fill(currentTheme.heroDivider).frame(width: 0.6, height: 34)
                    heroStatMetric(title: "全年收入", value: Formatters.currency(periodTotalIncome), valueColor: currentTheme.heroPrimaryText)
                    Rectangle().fill(currentTheme.heroDivider).frame(width: 0.6, height: 34)
                    heroStatMetric(title: "全年净结余", value: Formatters.currency(netBalance), valueColor: netBalance >= 0 ? currentTheme.heroPrimaryText : currentTheme.heroAlertText)
                }
            }
            .padding(16)
            .background(currentTheme.heroGradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: currentTheme.shadowColor, radius: 10, x: 0, y: 4)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(periodTitle)收支总览")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    if let rate = savingsRate, netBalance > 0 {
                        Text(String(format: "结余率 %.1f%%", rate))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.green.opacity(0.14), in: Capsule())
                            .foregroundStyle(Color.green)
                    }
                }

                HStack(spacing: 0) {
                    statMetric(title: "全年支出", value: Formatters.currency(periodTotalExpense), color: Color.primary)
                    Divider().frame(height: 34)
                    statMetric(title: "全年收入", value: Formatters.currency(periodTotalIncome), color: Color.green)
                    Divider().frame(height: 34)
                    statMetric(title: "全年净结余", value: Formatters.currency(netBalance), color: netBalance >= 0 ? themeAccent : Color.red)
                }
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var tagSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("#标签 花销汇总")
                    .font(.headline)
                Spacer()
                Text("点击查明细")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
            }

            ForEach(Array(periodTagStats.enumerated()), id: \.element.id) { idx, item in
                Button {
                    drilldownTag = item.tag
                } label: {
                    HStack(spacing: 10) {
                        Text("#\(item.tag)")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(themeAccent.opacity(0.13), in: Capsule())
                            .foregroundStyle(themeAccent)

                        Text("\(item.count) 笔")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            if item.expense > 0 {
                                Text("支 \(Formatters.currency(item.expense))")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.primary)
                            }
                            if item.income > 0 {
                                Text("收 \(Formatters.currency(item.income))")
                                    .font(.caption.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.green)
                            }
                        }

                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < periodTagStats.count - 1 {
                    Divider()
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Cards

    private var controlsCard: some View {
        VStack(spacing: 12) {
            HStack {
                Picker("周期", selection: $scope) {
                    ForEach(PeriodScope.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 130)

                Spacer()

                Picker("类型", selection: $selectedType) {
                    ForEach(TransactionType.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
            }

            HStack {
                Button {
                    shiftPeriod(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                        .frame(width: 34, height: 30)
                }

                Spacer()

                Text(periodTitle)
                    .font(.headline)
                    .monospacedDigit()

                Spacer()

                Button {
                    shiftPeriod(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                        .frame(width: 34, height: 30)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var overviewCard: some View {
        if isImmersive && !showYearlyHero {
            VStack(spacing: 12) {
                HStack(spacing: 0) {
                    heroStatMetric(
                        title: "总\(selectedType.title)",
                        value: Formatters.currency(totalAmount),
                        valueColor: currentTheme.heroPrimaryText
                    )
                    Rectangle().fill(currentTheme.heroDivider).frame(width: 0.6, height: 36)
                    heroStatMetric(
                        title: "记账笔数",
                        value: "\(scopedTransactions.count) 笔",
                        valueColor: currentTheme.heroPrimaryText
                    )
                    Rectangle().fill(currentTheme.heroDivider).frame(width: 0.6, height: 36)
                    heroStatMetric(
                        title: scope == .month ? "日均\(selectedType.title)" : "月均\(selectedType.title)",
                        value: Formatters.currency(averageAmount),
                        valueColor: currentTheme.heroPrimaryText
                    )
                }

                if totalAmount > 0 || previousPeriodTotal > 0 {
                    Rectangle()
                        .fill(currentTheme.heroDivider)
                        .frame(height: 0.6)
                        .padding(.horizontal, 14)
                    comparisonRow(onHero: true)
                        .padding(.horizontal, 14)
                }
            }
            .padding(.vertical, 16)
            .background(currentTheme.heroGradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: currentTheme.shadowColor, radius: 10, x: 0, y: 4)
        } else {
            VStack(spacing: 12) {
                HStack(spacing: 0) {
                    statMetric(
                        title: "总\(selectedType.title)",
                        value: Formatters.currency(totalAmount),
                        color: selectedType == .expense ? Color.primary : Color.green
                    )
                    Divider().frame(height: 36)
                    statMetric(
                        title: "记账笔数",
                        value: "\(scopedTransactions.count) 笔",
                        color: Color.primary
                    )
                    Divider().frame(height: 36)
                    statMetric(
                        title: scope == .month ? "日均\(selectedType.title)" : "月均\(selectedType.title)",
                        value: Formatters.currency(averageAmount),
                        color: Color.primary
                    )
                }

                if totalAmount > 0 || previousPeriodTotal > 0 {
                    Divider().padding(.horizontal, 14)
                    comparisonRow(onHero: false)
                        .padding(.horizontal, 14)
                }
            }
            .padding(.vertical, 14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private func comparisonRow(onHero: Bool) -> some View {
        let prevName = scope == .month ? "上月" : "去年"
        let diff = totalAmount - previousPeriodTotal

        if previousPeriodTotal <= 0 {
            HStack(spacing: 6) {
                Image(systemName: "chart.line.flattrend.xyaxis")
                    .font(.caption)
                    .foregroundStyle(onHero ? currentTheme.heroSecondaryText : Color.secondary)
                Text("\(prevName)暂无\(selectedType.title)记录可供对比")
                    .font(.caption)
                    .foregroundStyle(onHero ? currentTheme.heroSecondaryText : Color.secondary)
                Spacer()
            }
        } else {
            let pct = (abs(diff) / previousPeriodTotal) * 100
            let isUp = diff > 0.005
            let isDown = diff < -0.005
            let verb = selectedType == .expense ? (isUp ? "多花" : "少花") : (isUp ? "多收" : "少收")
            let badgeColor: Color = {
                if onHero { return currentTheme.heroPrimaryText }
                if !isUp && !isDown { return Color.secondary }
                if selectedType == .expense {
                    return isDown ? Color.green : Color.red
                } else {
                    return isUp ? Color.green : Color.orange
                }
            }()

            HStack(spacing: 6) {
                Image(systemName: isUp ? "arrow.up.right" : (isDown ? "arrow.down.right" : "equal"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(badgeColor)
                if isUp || isDown {
                    Text("较\(prevName)\(verb) \(Formatters.currency(abs(diff)))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(onHero ? currentTheme.heroPrimaryText : Color.primary)
                        .monospacedDigit()
                    Text(String(format: "%@%.1f%%", isUp ? "+" : "-", pct))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(onHero ? currentTheme.heroSubtleSurface : badgeColor.opacity(0.14), in: Capsule())
                        .foregroundStyle(badgeColor)
                } else {
                    Text("与\(prevName)持平")
                        .font(.caption)
                        .foregroundStyle(onHero ? currentTheme.heroSecondaryText : Color.secondary)
                }
                Spacer()
            }
        }
    }

    private func heroStatMetric(title: String, value: String, valueColor: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(currentTheme.heroSecondaryText)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .numericContentTransition()
                .animation(.spring(response: 0.34, dampingFraction: 0.84), value: value)
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }

    private func statMetric(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.secondary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .numericContentTransition()
                .animation(.spring(response: 0.34, dampingFraction: 0.84), value: value)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }

    private var donutChartCard: some View {
        let slices = categoryStats.map {
            DonutSlice(id: $0.id, amount: $0.amount, color: $0.category.color)
        }
        return VStack(alignment: .leading, spacing: 14) {
            Text("分类占比")
                .font(.headline)

            DonutChartView(
                slices: slices,
                centerTitle: "总\(selectedType.title)",
                centerValue: Formatters.currency(totalAmount)
            )
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: totalAmount)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: selectedType)

            let columns = [GridItem(.flexible()), GridItem(.flexible())]
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach(categoryStats.prefix(8)) { item in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(item.category.color)
                            .frame(width: 8, height: 8)
                        Text(item.category.name)
                            .font(.caption)
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer()
                        Text(String(format: "%.1f%%", item.ratio * 100))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var trendChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(scope == .month ? "每日趋势" : "每月趋势")
                .font(.headline)

            Chart(trendPoints) { point in
                BarMark(
                    x: .value("时间", point.index),
                    y: .value("金额", point.amount)
                )
                .foregroundStyle(selectedType == .expense ? themeAccent : Color.green)
                .cornerRadius(3)
            }
            .chartXAxis {
                if scope == .month {
                    AxisMarks(values: [1, 5, 10, 15, 20, 25, trendPoints.count]) { val in
                        AxisValueLabel {
                            if let day = val.as(Int.self) {
                                Text("\(day)日")
                                    .font(.caption2)
                            }
                        }
                    }
                } else {
                    AxisMarks(values: [1, 3, 5, 7, 9, 11]) { val in
                        AxisValueLabel {
                            if let month = val.as(Int.self) {
                                Text("\(month)月")
                                    .font(.caption2)
                            }
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4))
            }
            .frame(height: 185)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: totalAmount)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: scope)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: selectedType)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var rankingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("分类排行")
                    .font(.headline)
                Spacer()
                Text("点击查看明细")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
            }

            ForEach(categoryStats) { item in
                Button {
                    drilldownCategory = item.category
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(item.category.color.opacity(0.14))
                                .frame(width: 34, height: 34)
                            Image(systemName: item.category.icon)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(item.category.color)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(item.category.name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                Text("\(item.count)笔")
                                    .font(.caption2)
                                    .foregroundStyle(Color.secondary)
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color(.tertiarySystemFill))
                                        .frame(height: 5)
                                    Capsule()
                                        .fill(item.category.color)
                                        .frame(width: max(4, geo.size.width * item.ratio), height: 5)
                                }
                            }
                            .frame(height: 5)
                        }

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Formatters.currency(item.amount))
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Color.primary)
                            Text(String(format: "%.1f%%", item.ratio * 100))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Color.secondary)
                        }

                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var topTransactionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("单笔大额 Top \(topTransactions.count)")
                    .font(.headline)
                Spacer()
                Text(selectedType.title)
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
            }

            ForEach(Array(topTransactions.enumerated()), id: \.element.id) { idx, tx in
                let cat = store.category(for: tx.categoryId, type: tx.type)
                Button {
                    editingTransaction = tx
                } label: {
                    HStack(spacing: 10) {
                        Text("\(idx + 1)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .frame(width: 20, height: 20)
                            .background(
                                idx < 3 ? themeAccent.opacity(0.16) : Color(.tertiarySystemFill),
                                in: Circle()
                            )
                            .foregroundStyle(idx < 3 ? themeAccent : Color.secondary)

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
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                            Text("\(cat.name) · \(Formatters.shortDateFormatter.string(from: tx.date))")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }

                        Spacer()

                        Text(Formatters.currency(tx.netAmount))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(tx.type == .expense ? Color.primary : Color.green)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < topTransactions.count - 1 {
                    Divider().padding(.leading, 62)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func shiftPeriod(by value: Int) {
        let component: Calendar.Component = (scope == .month) ? .month : .year
        if let updated = Calendar.current.date(byAdding: component, value: value, to: selectedDate) {
            withAnimation(.easeInOut(duration: 0.22)) {
                selectedDate = updated
            }
        }
    }
}

// MARK: - Category Drill-Down Sheet

struct CategoryDetailSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let category: Category
    let periodTitle: String
    let transactions: [Transaction]

    @State private var editingTransaction: Transaction?

    private var liveTransactions: [Transaction] {
        let ids = Set(transactions.map { $0.id })
        return store.transactions
            .filter { ids.contains($0.id) && $0.categoryId == category.id }
            .sorted { $0.date > $1.date }
    }

    private var total: Double {
        liveTransactions.reduce(0) { $0 + $1.netAmount }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(category.color.opacity(0.16))
                                .frame(width: 44, height: 44)
                            Image(systemName: category.icon)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(category.color)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(periodTitle) · \(category.name)")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color.secondary)
                            Text(Formatters.currency(total))
                                .font(.title2.weight(.bold))
                                .monospacedDigit()
                        }

                        Spacer()

                        Text("\(liveTransactions.count) 笔")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(Color.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("账单明细") {
                    if liveTransactions.isEmpty {
                        Text("该分类下已无记录")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                    } else {
                        ForEach(liveTransactions) { tx in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(tx.note.isEmpty ? category.name : tx.note)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(Color.primary)
                                    Text("\(Formatters.shortDateFormatter.string(from: tx.date)) \(Formatters.timeFormatter.string(from: tx.date))")
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                                Spacer()
                                Text(Formatters.signedCurrency(tx.netAmount, type: tx.type))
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
            .navigationTitle(category.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $editingTransaction) { tx in
                AddTransactionSheet(editingTransaction: tx)
                    .environmentObject(store)
            }
        }
    }
}

// MARK: - Tag Drill-Down Sheet

struct TagTransactionsSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let tag: String
    let periodTitle: String
    let transactions: [Transaction]

    @State private var editingTransaction: Transaction?

    private var liveTransactions: [Transaction] {
        let ids = Set(transactions.map { $0.id })
        return store.transactions
            .filter { ids.contains($0.id) && $0.tags.contains(tag) }
            .sorted { $0.date > $1.date }
    }

    private var totalExpense: Double {
        store.total(for: .expense, in: liveTransactions)
    }

    private var totalIncome: Double {
        store.total(for: .income, in: liveTransactions)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(periodTitle) · #\(tag)")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color.secondary)
                            HStack(spacing: 12) {
                                Text("支 \(Formatters.currency(totalExpense))")
                                    .font(.title3.weight(.bold))
                                    .monospacedDigit()
                                if totalIncome > 0 {
                                    Text("收 \(Formatters.currency(totalIncome))")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.green)
                                        .monospacedDigit()
                                }
                            }
                        }
                        Spacer()
                        Text("\(liveTransactions.count) 笔")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(Color.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("标签账单明细") {
                    ForEach(liveTransactions) { tx in
                        let cat = store.category(for: tx.categoryId, type: tx.type)
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(cat.color.opacity(0.14))
                                    .frame(width: 34, height: 34)
                                Image(systemName: cat.icon)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(cat.color)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.note.isEmpty ? cat.name : tx.note)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                Text("\(cat.name) · \(Formatters.shortDateFormatter.string(from: tx.date))")
                                    .font(.caption2)
                                    .foregroundStyle(Color.secondary)
                            }
                            Spacer()
                            Text(Formatters.signedCurrency(tx.netAmount, type: tx.type))
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(tx.type == .expense ? Color.primary : Color.green)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { editingTransaction = tx }
                    }
                }
            }
            .navigationTitle("#\(tag)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $editingTransaction) { tx in
                AddTransactionSheet(editingTransaction: tx)
                    .environmentObject(store)
            }
        }
    }
}
