import SwiftUI
import UIKit

struct AssetsTabView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue
    @AppStorage("privacyMode") private var privacyMode: Bool = false

    @State private var showAddAccountSheet = false
    @State private var showTransferSheet = false
    @State private var editingAccount: AssetAccount?
    @State private var inspectingAccount: AssetAccount?
    @State private var quickAddAccount: AssetAccount?
    @State private var accountToDelete: AssetAccount?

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

    var body: some View {
        NavigationStack {
            List {
                // Net Worth Overview Card
                Section {
                    overviewCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                // Accounts List
                Section {
                    if store.accounts.isEmpty {
                        EmptyStateView(
                            title: "暂无资金账户",
                            systemImage: "creditcard",
                            description: "点右上角「+」添加你的微信、支付宝或银行卡账户"
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(store.accounts) { acc in
                            accountRow(acc)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    inspectingAccount = acc
                                }
                                .contextMenu {
                                    Button {
                                        quickAddAccount = acc
                                    } label: {
                                        Label("用\(acc.name)记一笔", systemImage: "plus.circle")
                                    }
                                    Button {
                                        editingAccount = acc
                                    } label: {
                                        Label("编辑账户 / 校准余额", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        accountToDelete = acc
                                    } label: {
                                        Label("删除账户", systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        accountToDelete = acc
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                    Button {
                                        editingAccount = acc
                                    } label: {
                                        Label("编辑", systemImage: "pencil")
                                    }
                                    .tint(themeAccent)
                                }
                        }
                    }
                } header: {
                    HStack {
                        Text("我的账户（\(store.accounts.count)）")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("点击查流水 / 校准余额")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                    }
                    .textCase(nil)
                } footer: {
                    Text("记账时选择对应账户会自动同步增减余额；左滑可编辑或删除账户，删除账户不会删除历史账单记录。")
                }

                // Recent Account Transfers
                if !store.transfers.isEmpty {
                    Section("最近转账记录") {
                        ForEach(store.transfers.prefix(10)) { tr in
                            let fromName = store.account(for: tr.fromAccountId)?.name ?? "已删除账户"
                            let toName = store.account(for: tr.toAccountId)?.name ?? "已删除账户"
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(themeAccent.opacity(0.14))
                                        .frame(width: 36, height: 36)
                                    Image(systemName: "arrow.left.arrow.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(themeAccent)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(fromName) → \(toName)")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(Color.primary)
                                    HStack(spacing: 5) {
                                        Text(Formatters.dateTimeFormatter.string(from: tr.date))
                                            .font(.caption2)
                                            .foregroundStyle(Color.secondary)
                                        if !tr.note.isEmpty {
                                            Text("· \(tr.note)")
                                                .font(.caption2)
                                                .foregroundStyle(Color.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }

                                Spacer()

                                Text(Formatters.maskedCurrency(tr.amount, isHidden: privacyMode))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.primary)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        store.deleteTransfer(id: tr.id)
                                    }
                                } label: {
                                    Label("撤销", systemImage: "arrow.uturn.backward")
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(pageBg)
            .navigationTitle("资产")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if store.accounts.count >= 2 {
                        Button {
                            showTransferSheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.left.arrow.right")
                                    .font(.caption.weight(.semibold))
                                Text("转账")
                                    .font(.subheadline)
                            }
                        }
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                privacyMode.toggle()
                            }
                        } label: {
                            Image(systemName: privacyMode ? "eye.slash" : "eye")
                                .font(.subheadline.weight(.medium))
                        }
                        .accessibilityLabel(privacyMode ? "显示金额" : "隐藏金额")

                        Button {
                            showAddAccountSheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.body.weight(.semibold))
                        }
                        .accessibilityLabel("新增资金账户")
                    }
                }
            }
            .sheet(isPresented: $showAddAccountSheet) {
                AccountEditorSheet(editingAccount: nil)
                    .environmentObject(store)
            }
            .sheet(item: $editingAccount) { acc in
                AccountEditorSheet(editingAccount: acc)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showTransferSheet) {
                AccountTransferSheet()
                    .environmentObject(store)
            }
            .sheet(item: $inspectingAccount) { acc in
                AccountDetailSheet(
                    accountId: acc.id,
                    onEdit: {
                        inspectingAccount = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            editingAccount = store.account(for: acc.id) ?? acc
                        }
                    },
                    onQuickAdd: {
                        inspectingAccount = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            quickAddAccount = store.account(for: acc.id) ?? acc
                        }
                    }
                )
                .environmentObject(store)
            }
            .sheet(item: $quickAddAccount) { acc in
                AddTransactionSheet(initialAccountId: acc.id)
                    .environmentObject(store)
            }
            .alert(
                "删除账户「\(accountToDelete?.name ?? "")」？",
                isPresented: Binding(
                    get: { accountToDelete != nil },
                    set: { if !$0 { accountToDelete = nil } }
                )
            ) {
                Button("取消", role: .cancel) { accountToDelete = nil }
                Button("删除", role: .destructive) {
                    if let target = accountToDelete {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.deleteAccount(id: target.id)
                        }
                    }
                    accountToDelete = nil
                }
            } message: {
                Text("删除后仅移除该账户及其转账记录，已记下的历史账单明细会被完整保留。")
            }
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private var overviewCard: some View {
        if isImmersive {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("净资产")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(currentTheme.heroSecondaryText)
                    Text(Formatters.maskedCurrency(store.netWorth, isHidden: privacyMode))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .numericContentTransition()
                        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: store.netWorth)
                        .animation(.easeInOut(duration: 0.22), value: privacyMode)
                        .foregroundStyle(store.netWorth >= 0 ? currentTheme.heroPrimaryText : currentTheme.heroAlertText)
                }

                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("总资产")
                            .font(.caption)
                            .foregroundStyle(currentTheme.heroSecondaryText)
                        Text(Formatters.maskedCurrency(store.totalPositiveAssets, isHidden: privacyMode))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .numericContentTransition()
                            .animation(.easeInOut(duration: 0.22), value: privacyMode)
                            .foregroundStyle(currentTheme.heroPrimaryText)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("总负债")
                            .font(.caption)
                            .foregroundStyle(currentTheme.heroSecondaryText)
                        Text(Formatters.maskedCurrency(store.totalLiabilities, isHidden: privacyMode))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .numericContentTransition()
                            .animation(.easeInOut(duration: 0.22), value: privacyMode)
                            .foregroundStyle(store.totalLiabilities > 0 ? currentTheme.heroAlertText : currentTheme.heroSecondaryText)
                    }

                    Spacer()
                }
            }
            .padding(18)
            .background(currentTheme.heroGradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: currentTheme.shadowColor, radius: 10, x: 0, y: 4)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("净资产")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.secondary)
                    Text(Formatters.maskedCurrency(store.netWorth, isHidden: privacyMode))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .numericContentTransition()
                        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: store.netWorth)
                        .animation(.easeInOut(duration: 0.22), value: privacyMode)
                        .foregroundStyle(store.netWorth >= 0 ? Color.primary : Color.red)
                }

                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("总资产")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Text(Formatters.maskedCurrency(store.totalPositiveAssets, isHidden: privacyMode))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .numericContentTransition()
                            .animation(.easeInOut(duration: 0.22), value: privacyMode)
                            .foregroundStyle(Color.green)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("总负债")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Text(Formatters.maskedCurrency(store.totalLiabilities, isHidden: privacyMode))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .numericContentTransition()
                            .animation(.easeInOut(duration: 0.22), value: privacyMode)
                            .foregroundStyle(store.totalLiabilities > 0 ? Color.red : Color.secondary)
                    }

                    Spacer()
                }
            }
            .padding(18)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func accountRow(_ acc: AssetAccount) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(acc.color.opacity(0.15))
                    .frame(width: 42, height: 42)
                Image(systemName: acc.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(acc.color)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(acc.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Color.primary)
                    if !acc.includeInTotal {
                        Text("不计入净资产")
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(Color.secondary)
                    }
                }
                Text(acc.kind.title)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(Formatters.maskedCurrency(acc.balance, isHidden: privacyMode))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(acc.balance < 0 ? Color.red : Color.primary)
                if acc.balance < 0 && !privacyMode {
                    Text("待还")
                        .font(.caption2)
                        .foregroundStyle(Color.red)
                }
            }
        }
        .padding(.vertical, 3)
    }
}

// MARK: - Account Detail Sheet (Balance Calibration + Account Ledger)

struct AccountDetailSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue
    @AppStorage("privacyMode") private var privacyMode: Bool = false

    let accountId: String
    let onEdit: () -> Void
    let onQuickAdd: () -> Void

    @State private var showBalanceAlert = false
    @State private var newBalanceText = ""
    @State private var editingTransaction: Transaction?

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var account: AssetAccount? {
        store.account(for: accountId)
    }

    private var accountTransactions: [Transaction] {
        store.transactions
            .filter { $0.accountId == accountId }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                if let acc = account {
                    Section {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(acc.color.opacity(0.16))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: acc.icon)
                                        .font(.system(size: 19, weight: .semibold))
                                        .foregroundStyle(acc.color)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(acc.kind.title)
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                    Text(Formatters.maskedCurrency(acc.balance, isHidden: privacyMode))
                                        .font(.title2.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(acc.balance < 0 ? Color.red : Color.primary)
                                }
                                Spacer()
                            }

                            HStack(spacing: 10) {
                                Button {
                                    onQuickAdd()
                                } label: {
                                    Label("记一笔", systemImage: "plus")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(currentTheme.buttonColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .foregroundStyle(currentTheme.onButtonColor)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    newBalanceText = Formatters.plainAmount(acc.balance)
                                    showBalanceAlert = true
                                } label: {
                                    Label("校准余额", systemImage: "slider.horizontal.3")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .foregroundStyle(Color.primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("关联收支明细（\(accountTransactions.count) 笔）") {
                    if accountTransactions.isEmpty {
                        EmptyStateView(
                            title: "暂无关联明细",
                            systemImage: "doc.plaintext",
                            description: "记账时选择此账户后，流水会自动归集到这里并同步余额"
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(accountTransactions) { tx in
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
                                    Text("\(cat.name) · \(Formatters.dateTimeFormatter.string(from: tx.date))")
                                        .font(.caption2)
                                        .foregroundStyle(Color.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Formatters.maskedSignedCurrency(tx.netAmount, type: tx.type, isHidden: privacyMode))
                                        .font(.subheadline.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(tx.isFullyRefunded ? Color.secondary : (tx.type == .expense ? Color.primary : Color.green))
                                    if tx.hasRefund {
                                        Text(privacyMode ? "已退款" : "已退 \(Formatters.currency(tx.effectiveRefunded))")
                                            .font(.caption2)
                                            .foregroundStyle(Color.green)
                                    }
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { editingTransaction = tx }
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
            .scrollContentBackground(.hidden)
            .background(currentTheme.effectivePageBackground(style: themeStyle))
            .navigationTitle(account?.name ?? "账户详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("编辑账户") { onEdit() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .alert("校准当前余额", isPresented: $showBalanceAlert) {
                TextField("输入当前真实余额（负债填负数）", text: $newBalanceText)
                    .keyboardType(.numbersAndPunctuation)
                Button("取消", role: .cancel) {}
                Button("确认") {
                    let cleaned = newBalanceText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let val = Double(cleaned) {
                        store.adjustAccountBalance(id: accountId, newBalance: val)
                    }
                }
            } message: {
                Text("直接修改此账户的当前余额，不会产生额外收支流水。")
            }
            .sheet(item: $editingTransaction) { tx in
                AddTransactionSheet(editingTransaction: tx)
                    .environmentObject(store)
            }
        }
    }
}

// MARK: - Add / Edit Account Sheet

struct AccountEditorSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let editingAccount: AssetAccount?

    @State private var name = ""
    @State private var kind: AccountKind = .bank
    @State private var icon = "creditcard.fill"
    @State private var colorHex = "2563EB"
    @State private var balanceText = ""
    @State private var isDebt = false
    @State private var includeInTotal = true

    private var isEditing: Bool { editingAccount != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("账户名称（如：招商银行、余额宝、花呗）", text: $name)

                    Picker("账户类型", selection: $kind) {
                        ForEach(AccountKind.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }

                    HStack {
                        Text(isDebt ? "-¥" : "¥")
                            .font(.headline)
                            .foregroundStyle(isDebt ? Color.red : Color.secondary)
                        TextField(isDebt ? "当前欠款金额" : "当前余额（默认 0）", text: $balanceText)
                            .keyboardType(.decimalPad)
                            .monospacedDigit()
                    }

                    Toggle("计为负债（欠款）", isOn: $isDebt)
                    Toggle("计入总净资产", isOn: $includeInTotal)
                } header: {
                    Text("账户信息")
                } footer: {
                    Text("如信用卡、花呗等未还账单可开启「计为负债（欠款）」，系统将按负数保存并计入总负债。")
                }

                Section("颜色") {
                    let cols = Array(repeating: GridItem(.flexible()), count: 7)
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(Category.selectableColors, id: \.self) { hex in
                            Button {
                                colorHex = hex
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 30, height: 30)
                                    if colorHex == hex {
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
                        ForEach(AssetAccount.selectableIcons, id: \.self) { item in
                            let isSelected = icon == item
                            Button {
                                icon = item
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? Color(hex: colorHex) : Color(.secondarySystemFill))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: item)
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
            .navigationTitle(isEditing ? "编辑资金账户" : "新增资金账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "保存" : "添加") {
                        let rawNum = abs(Double(balanceText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0)
                        let finalBalance = isDebt ? -rawNum : rawNum

                        if var existing = editingAccount {
                            existing.name = name
                            existing.kind = kind
                            existing.icon = icon
                            existing.colorHex = colorHex
                            existing.balance = finalBalance
                            existing.includeInTotal = includeInTotal
                            store.updateAccount(existing)
                        } else {
                            store.addAccount(
                                name: name,
                                kind: kind,
                                icon: icon,
                                colorHex: colorHex,
                                balance: finalBalance,
                                includeInTotal: includeInTotal
                            )
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let acc = editingAccount {
                    name = acc.name
                    kind = acc.kind
                    icon = acc.icon
                    colorHex = acc.colorHex
                    isDebt = acc.balance < 0
                    balanceText = acc.balance == 0 ? "" : Formatters.plainAmount(abs(acc.balance))
                    includeInTotal = acc.includeInTotal
                }
            }
            .onChange(of: kind) { newKind in
                if !isEditing {
                    icon = newKind.defaultIcon
                }
            }
        }
    }
}

// MARK: - Account Transfer Sheet

struct AccountTransferSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    @State private var fromAccountId = ""
    @State private var toAccountId = ""
    @State private var amountText = ""
    @State private var note = ""
    @State private var date = Date()

    private var parsedAmount: Double {
        Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    private var canSubmit: Bool {
        !fromAccountId.isEmpty && !toAccountId.isEmpty && fromAccountId != toAccountId && parsedAmount > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("转出与转入账户") {
                    Picker("转出账户", selection: $fromAccountId) {
                        ForEach(store.accounts) { acc in
                            Text("\(acc.name)（\(Formatters.currency(acc.balance))）").tag(acc.id)
                        }
                    }

                    Picker("转入账户", selection: $toAccountId) {
                        ForEach(store.accounts) { acc in
                            Text("\(acc.name)（\(Formatters.currency(acc.balance))）").tag(acc.id)
                        }
                    }
                }

                Section {
                    HStack {
                        Text("¥")
                            .font(.headline)
                            .foregroundStyle(Color.secondary)
                        TextField("转账金额", text: $amountText)
                            .keyboardType(.decimalPad)
                            .monospacedDigit()
                    }

                    TextField("备注（如：提现、还花呗，选填）", text: $note)

                    DatePicker("时间", selection: $date, displayedComponents: [.date, .hourAndMinute])
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                } footer: {
                    Text("账户间转账仅同步调整两个账户余额，不会计入月度支出或收入统计。")
                }
            }
            .navigationTitle("账户转账")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认转账") {
                        store.addTransfer(
                            fromId: fromAccountId,
                            toId: toAccountId,
                            amount: parsedAmount,
                            note: note,
                            date: date
                        )
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSubmit)
                }
            }
            .onAppear {
                if store.accounts.count >= 2 {
                    fromAccountId = store.accounts[0].id
                    toAccountId = store.accounts[1].id
                }
            }
        }
    }
}
