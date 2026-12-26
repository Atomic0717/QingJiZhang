import SwiftUI
import Charts

struct StatisticsTabView: View {
    @EnvironmentObject private var store: LedgerStore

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

    @State private var scope: PeriodScope = .month
    @State private var selectedType: TransactionType = .expense
    @State private var selectedDate: Date = Date()

    private var scopedTransactions: [Transaction] {
        let base: [Transaction]
        switch scope {
        case .month:
            base = store.transactions(inMonth: selectedDate)
        case .year:
            let year = Calendar.current.component(.year, from: selectedDate)
            base = store.transactions(inYear: year)
        }
        return base.filter { $0.type == selectedType }
    }

    private var totalAmount: Double {
        scopedTransactions.reduce(0) { $0 + $1.amount }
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
        return grouped.map { catId, items in
            let sum = items.reduce(0) { $0 + $1.amount }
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
                    totals[d] += tx.amount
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
                    totals[m] += tx.amount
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
            ScrollView {
                VStack(spacing: 16) {
                    // Scope & Type controls
                    controlsCard

                    // Overview strip
                    overviewCard

                    if scopedTransactions.isEmpty {
                        ContentUnavailableView {
                            Label("暂无统计数据", systemImage: "chart.pie")
                        } description: {
                            Text("该时间段内还没有\(selectedType.title)记录")
                        }
                        .padding(.vertical, 44)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        donutChartCard
                        trendChartCard
                        rankingCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
        }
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
                        .foregroundStyle(.secondary)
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
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 30)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var overviewCard: some View {
        HStack(spacing: 0) {
            statMetric(
                title: "总\(selectedType.title)",
                value: Formatters.currency(totalAmount),
                color: selectedType == .expense ? .primary : .green
            )
            Divider().frame(height: 36)
            statMetric(
                title: "记账笔数",
                value: "\(scopedTransactions.count) 笔",
                color: .primary
            )
            Divider().frame(height: 36)
            statMetric(
                title: scope == .month ? "日均\(selectedType.title)" : "月均\(selectedType.title)",
                value: Formatters.currency(averageAmount),
                color: .primary
            )
        }
        .padding(.vertical, 14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func statMetric(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }

    private var donutChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("分类占比")
                .font(.headline)

            Chart(categoryStats) { item in
                SectorMark(
                    angle: .value("金额", item.amount),
                    innerRadius: .ratio(0.62),
                    angularInset: 2
                )
                .cornerRadius(5)
                .foregroundStyle(item.category.color)
            }
            .frame(height: 210)
            .chartBackground { _ in
                VStack(spacing: 3) {
                    Text("总\(selectedType.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Formatters.currency(totalAmount))
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
                .frame(maxWidth: 110)
            }

            // Clean grid legend
            let columns = [GridItem(.flexible()), GridItem(.flexible())]
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach(categoryStats.prefix(8)) { item in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(item.category.color)
                            .frame(width: 8, height: 8)
                        Text(item.category.name)
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer()
                        Text(String(format: "%.1f%%", item.ratio * 100))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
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
                .foregroundStyle(selectedType == .expense ? Color.accentColor : Color.green)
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
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var rankingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("分类排行")
                .font(.headline)

            ForEach(categoryStats) { item in
                VStack(spacing: 6) {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(item.category.color.opacity(0.14))
                                .frame(width: 34, height: 34)
                            Image(systemName: item.category.icon)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(item.category.color)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(item.category.name)
                                    .font(.subheadline.weight(.medium))
                                Text("\(item.count)笔")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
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
                            Text(String(format: "%.1f%%", item.ratio * 100))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func shiftPeriod(by value: Int) {
        let component: Calendar.Component = (scope == .month) ? .month : .year
        if let updated = Calendar.current.date(byAdding: component, value: value, to: selectedDate) {
            withAnimation(.snappy) {
                selectedDate = updated
            }
        }
    }
}
