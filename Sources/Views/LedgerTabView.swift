import SwiftUI
import UIKit

struct LedgerTabView: View {
    @EnvironmentObject private var store: LedgerStore

    @State private var selectedMonth: Date = Date()
    @State private var searchText: String = ""
    @State private var showAddSheet: Bool = false
    @State private var editingTransaction: Transaction?
    @State private var showBudgetSheet: Bool = false

    private var monthTransactions: [Transaction] {
        store.transactions(inMonth: selectedMonth, searchText: searchText)
    }

    private var allMonthTransactions: [Transaction] {
        store.transactions(inMonth: selectedMonth)
    }

    private var monthExpense: Double {
        store.total(for: .expense, in: allMonthTransactions)
    }

    private var monthIncome: Double {
        store.total(for: .income, in: allMonthTransactions)
    }

    private var monthBalance: Double {
        monthIncome - monthExpense
    }

    private var dailyGroups: [LedgerStore.DailyGroup] {
        store.groupedByDay(monthTransactions)
    }

    private var isCurrentMonth: Bool {
        Calendar.current.isDate(selectedMonth, equalTo: Date(), toGranularity: .month)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                List {
                    Section {
                        summaryCard
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }

                    if dailyGroups.isEmpty {
                        Section {
                            emptyStateView
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        ForEach(dailyGroups) { group in
                            Section {
                                ForEach(group.items) { tx in
                                    transactionRow(tx)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            editingTransaction = tx
                                        }
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            Button(role: .destructive) {
                                                let gen = UIImpactFeedbackGenerator(style: .medium)
                                                gen.impactOccurred()
                                                withAnimation {
                                                    store.deleteTransaction(id: tx.id)
                                                }
                                            } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                }
                            } header: {
                                dayHeader(group)
                            }
                        }
                    }

                    // Bottom spacer so floating button doesn't obscure last row
                    Color.clear
                        .frame(height: 64)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "搜索备注或分类")

                // Floating quick-add button
                Button {
                    let gen = UIImpactFeedbackGenerator(style: .light)
                    gen.impactOccurred()
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(Color.accentColor, in: Circle())
                        .shadow(color: Color.accentColor.opacity(0.35), radius: 10, x: 0, y: 5)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 18)
                .accessibilityLabel("记一笔")
            }
            .navigationTitle("轻记账")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    monthSwitcher
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !isCurrentMonth {
                        Button("本月") {
                            withAnimation(.snappy) {
                                selectedMonth = Date()
                            }
                        }
                        .font(.subheadline.weight(.medium))
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddTransactionSheet()
                    .environmentObject(store)
            }
            .sheet(item: $editingTransaction) { tx in
                AddTransactionSheet(editingTransaction: tx)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showBudgetSheet) {
                BudgetEditorSheet()
                    .environmentObject(store)
                    .presentationDetents([.medium])
            }
        }
    }

    // MARK: - Header & Summary Card

    private var monthSwitcher: some View {
        HStack(spacing: 14) {
            Button {
                shiftMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
            }

            Text(Formatters.monthFormatter.string(from: selectedMonth))
                .font(.headline)
                .monospacedDigit()

            Button {
                shiftMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("本月支出")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(Formatters.currency(monthExpense))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }

            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("本月收入")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Formatters.currency(monthIncome))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.green)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("本月结余")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Formatters.currency(monthBalance))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(monthBalance >= 0 ? Color.primary : Color.red)
                }

                Spacer()
            }

            Divider()

            budgetSection
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var budgetSection: some View {
        if store.monthlyBudget > 0 {
            let ratio = monthExpense / store.monthlyBudget
            let clamped = min(max(ratio, 0), 1)
            let isOver = ratio > 1.0
            let isWarning = ratio >= 0.8 && !isOver
            let barColor: Color = isOver ? .red : (isWarning ? .orange : .accentColor)
            let remaining = store.monthlyBudget - monthExpense

            Button {
                showBudgetSheet = true
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        HStack(spacing: 5) {
                            Text("月度预算 \(Formatters.currency(store.monthlyBudget))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            if isOver {
                                Text("已超支")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.red.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.red)
                            } else if isWarning {
                                Text("即将用完")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.orange)
                            }
                        }

                        Spacer()

                        Text(isOver ? "超支 \(Formatters.currency(abs(remaining)))" : "剩余 \(Formatters.currency(remaining))")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isOver ? Color.red : Color.primary)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color(.tertiarySystemFill))
                                .frame(height: 7)
                            Capsule()
                                .fill(barColor)
                                .frame(width: geo.size.width * clamped, height: 7)
                                .animation(.easeOut(duration: 0.25), value: clamped)
                        }
                    }
                    .frame(height: 7)

                    HStack {
                        Text(String(format: "已使用 %.0f%%", ratio * 100))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let daily = store.remainingDailyBudget(forMonth: selectedMonth, spent: monthExpense), !isOver {
                            Text("日均可用 \(Formatters.currency(daily))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .buttonStyle(.plain)
        } else {
            Button {
                showBudgetSheet = true
            } label: {
                HStack {
                    Image(systemName: "slider.horizontal.3")
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                    Text("设置月度预算，掌握每日消费节奏")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - List Rows

    private func dayHeader(_ group: LedgerStore.DailyGroup) -> some View {
        HStack {
            Text(Formatters.dayHeaderFormatter.string(from: group.date))
                .font(.caption.weight(.medium))
            Spacer()
            HStack(spacing: 10) {
                if group.incomeTotal > 0 {
                    Text("收 \(Formatters.currency(group.incomeTotal))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                if group.expenseTotal > 0 {
                    Text("支 \(Formatters.currency(group.expenseTotal))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .textCase(nil)
    }

    private func transactionRow(_ tx: Transaction) -> some View {
        let cat = store.category(for: tx.categoryId, type: tx.type)
        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(cat.color.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: cat.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(cat.color)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(cat.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    Text(Formatters.timeFormatter.string(from: tx.date))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    if !tx.note.isEmpty {
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Text(tx.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            Text(Formatters.signedCurrency(tx.amount, type: tx.type))
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(tx.type == .expense ? Color.primary : Color.green)
        }
        .padding(.vertical, 3)
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label(searchText.isEmpty ? "本月暂无账单" : "未找到匹配记录", systemImage: searchText.isEmpty ? "tray" : "magnifyingglass")
        } description: {
            Text(searchText.isEmpty ? "点击右下角「+」开始记录第一笔收支" : "试试更换搜索关键词")
        }
        .padding(.vertical, 36)
    }

    private func shiftMonth(by value: Int) {
        if let updated = Calendar.current.date(byAdding: .month, value: value, to: selectedMonth) {
            withAnimation(.snappy) {
                selectedMonth = updated
            }
        }
    }
}
