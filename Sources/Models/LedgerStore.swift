import Foundation
import SwiftUI

enum LedgerPersistence {
    static var dataFileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("qingjizhang_data.json")
    }

    static func loadPayload() -> BackupPayload {
        let url = dataFileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            return BackupPayload()
        }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var payload = try decoder.decode(BackupPayload.self, from: data)
            if payload.categories.isEmpty {
                payload.categories = Category.allDefaults
            }

            // Lossless migration from v1/v2/v3 -> v4/v5: add "生活费" income category if absent
            if payload.version < 5 {
                if !payload.categories.contains(where: { $0.id == Category.allowanceIncomeCategory.id || ($0.type == .income && $0.name == "生活费") }) {
                    if let salaryIdx = payload.categories.firstIndex(where: { $0.id == "inc_salary" }) {
                        payload.categories.insert(Category.allowanceIncomeCategory, at: salaryIdx + 1)
                    } else {
                        payload.categories.append(Category.allowanceIncomeCategory)
                    }
                }
                if payload.accounts.isEmpty {
                    payload.accounts = AssetAccount.defaultAccounts
                }
                payload.version = 5
                savePayload(payload)
            }

            payload.monthlyBudget = max(0, payload.monthlyBudget)
            payload.transactions.sort { $0.date > $1.date }
            payload.transfers.sort { $0.date > $1.date }
            return payload
        } catch {
            return BackupPayload()
        }
    }

    static func savePayload(_ payload: BackupPayload) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(payload)
            try data.write(to: dataFileURL, options: [.atomic])
        } catch {
            // Keep running safely if disk write fails
        }
    }

    static func appendFromShortcut(
        amount: Double,
        type: TransactionType,
        categoryName: String?,
        note: String?
    ) -> (transaction: Transaction, categoryDisplayName: String) {
        var payload = loadPayload()
        let rounded = (max(0, amount) * 100).rounded() / 100
        let trimmedCat = (categoryName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        let matchedCategory: Category
        if !trimmedCat.isEmpty,
           let exact = payload.categories.first(where: { $0.type == type && $0.name == trimmedCat }) {
            matchedCategory = exact
        } else if !trimmedCat.isEmpty,
                  let partial = payload.categories.first(where: { $0.type == type && $0.name.contains(trimmedCat) }) {
            matchedCategory = partial
        } else {
            let defaultId = type == .expense ? "exp_food" : "inc_salary"
            matchedCategory = payload.categories.first(where: { $0.id == defaultId })
                ?? payload.categories.first(where: { $0.type == type && !$0.isHidden })
                ?? payload.categories.first(where: { $0.type == type })
                ?? Category(id: type == .expense ? "exp_other" : "inc_other", name: "其他", icon: "ellipsis.circle.fill", colorHex: "64748B", type: type)
        }

        let tx = Transaction(
            amount: rounded,
            type: type,
            categoryId: matchedCategory.id,
            accountId: nil,
            note: (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            date: Date()
        )
        payload.transactions.insert(tx, at: 0)
        payload.transactions.sort { $0.date > $1.date }
        payload.version = 5
        payload.exportedAt = Date()
        savePayload(payload)
        return (tx, matchedCategory.name)
    }
}

enum SyncFolderError: LocalizedError {
    case notConfigured
    case accessDenied
    case backupFileNotFound

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "尚未绑定 iCloud 云盘同步文件夹。"
        case .accessDenied:
            return "无法访问已绑定的文件夹，请重新选择 iCloud 云盘文件夹。"
        case .backupFileNotFound:
            return "该文件夹中尚未找到「轻记账_云端备份.json」备份文件。"
        }
    }
}

@MainActor
final class LedgerStore: ObservableObject {
    @Published var transactions: [Transaction] = []
    @Published var categories: [Category] = Category.allDefaults
    @Published var accounts: [AssetAccount] = AssetAccount.defaultAccounts
    @Published var transfers: [AccountTransfer] = []
    @Published var monthlyBudget: Double = 0
    @Published var recurringRules: [RecurringRule] = []
    @Published var lastBackupDate: Date?
    @Published var autoGeneratedNotice: String?

    @Published var syncFolderName: String?
    @Published var lastCloudSyncDate: Date?

    private let syncBookmarkKey = "icloudSyncBookmarkData"
    private let syncFolderNameKey = "icloudSyncFolderName"
    private let lastCloudSyncKey = "icloudLastSyncTimestamp"
    private let autoSyncKey = "autoSyncToCloudFolder"
    private let cloudBackupFilename = "轻记账_云端备份.json"

    init() {
        syncFolderName = UserDefaults.standard.string(forKey: syncFolderNameKey)
        let ts = UserDefaults.standard.double(forKey: lastCloudSyncKey)
        if ts > 0 {
            lastCloudSyncDate = Date(timeIntervalSince1970: ts)
        }
        reloadFromDisk()
        processDueRecurringRules()
    }

    // MARK: - Persistence

    func reloadFromDisk() {
        let payload = LedgerPersistence.loadPayload()
        self.monthlyBudget = payload.monthlyBudget
        self.categories = payload.categories
        self.transactions = payload.transactions
        self.recurringRules = payload.recurringRules
        self.accounts = payload.accounts
        self.transfers = payload.transfers
        self.lastBackupDate = payload.lastBackupDate
    }

    private func save() {
        let payload = BackupPayload(
            version: 5,
            exportedAt: Date(),
            monthlyBudget: monthlyBudget,
            categories: categories,
            transactions: transactions,
            recurringRules: recurringRules,
            accounts: accounts,
            transfers: transfers,
            lastBackupDate: lastBackupDate
        )
        LedgerPersistence.savePayload(payload)

        if UserDefaults.standard.bool(forKey: autoSyncKey), hasSyncFolderBound {
            _ = try? backupToSyncFolder(updateReminderDate: false)
        }
    }

    // MARK: - iCloud Drive Sync Folder (SideStore & TrollStore Friendly)

    var hasSyncFolderBound: Bool {
        UserDefaults.standard.data(forKey: syncBookmarkKey) != nil
    }

    func bindSyncFolder(url: URL) throws -> String {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        let bookmark = try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        let name = url.lastPathComponent.isEmpty ? "iCloud 云盘" : url.lastPathComponent
        UserDefaults.standard.set(bookmark, forKey: syncBookmarkKey)
        UserDefaults.standard.set(name, forKey: syncFolderNameKey)
        self.syncFolderName = name
        return name
    }

    func clearSyncFolderBinding() {
        UserDefaults.standard.removeObject(forKey: syncBookmarkKey)
        UserDefaults.standard.removeObject(forKey: syncFolderNameKey)
        UserDefaults.standard.set(false, forKey: autoSyncKey)
        self.syncFolderName = nil
    }

    private func resolveSyncFolderURL() throws -> URL {
        guard let bookmark = UserDefaults.standard.data(forKey: syncBookmarkKey) else {
            throw SyncFolderError.notConfigured
        }
        var isStale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale)
        if isStale {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            if let refreshed = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
                UserDefaults.standard.set(refreshed, forKey: syncBookmarkKey)
            }
        }
        return url
    }

    @discardableResult
    func backupToSyncFolder(updateReminderDate: Bool = true) throws -> Date {
        let folderURL = try resolveSyncFolderURL()
        let accessed = folderURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { folderURL.stopAccessingSecurityScopedResource() }
        }
        guard accessed else { throw SyncFolderError.accessDenied }

        let targetURL = folderURL.appendingPathComponent(cloudBackupFilename)
        let jsonString = generateBackupJSON()
        let data = Data(jsonString.utf8)
        try data.write(to: targetURL, options: [.atomic])

        let now = Date()
        self.lastCloudSyncDate = now
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastCloudSyncKey)
        if updateReminderDate {
            self.lastBackupDate = now
            let payload = BackupPayload(
                version: 5,
                exportedAt: now,
                monthlyBudget: monthlyBudget,
                categories: categories,
                transactions: transactions,
                recurringRules: recurringRules,
                accounts: accounts,
                transfers: transfers,
                lastBackupDate: now
            )
            LedgerPersistence.savePayload(payload)
        }
        return now
    }

    func restoreFromSyncFolder(replaceExisting: Bool) throws -> Int {
        let folderURL = try resolveSyncFolderURL()
        let accessed = folderURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { folderURL.stopAccessingSecurityScopedResource() }
        }
        guard accessed else { throw SyncFolderError.accessDenied }

        let targetURL = folderURL.appendingPathComponent(cloudBackupFilename)
        guard FileManager.default.fileExists(atPath: targetURL.path) else {
            throw SyncFolderError.backupFileNotFound
        }
        let data = try Data(contentsOf: targetURL)
        return try importBackupJSON(from: data, replaceExisting: replaceExisting)
    }

    // MARK: - Asset Accounts & Transfers

    var netWorth: Double {
        accounts.filter { $0.includeInTotal }.reduce(0) { $0 + $1.balance }
    }

    var totalPositiveAssets: Double {
        accounts.filter { $0.includeInTotal && $0.balance > 0 }.reduce(0) { $0 + $1.balance }
    }

    var totalLiabilities: Double {
        accounts.filter { $0.includeInTotal && $0.balance < 0 }.reduce(0) { $0 + abs($1.balance) }
    }

    func account(for id: String?) -> AssetAccount? {
        guard let id else { return nil }
        return accounts.first(where: { $0.id == id })
    }

    func addAccount(
        name: String,
        kind: AccountKind,
        icon: String,
        colorHex: String,
        balance: Double,
        includeInTotal: Bool = true
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let acc = AssetAccount(
            name: trimmed,
            kind: kind,
            icon: icon,
            colorHex: colorHex,
            balance: balance,
            includeInTotal: includeInTotal
        )
        accounts.append(acc)
        save()
    }

    func updateAccount(_ updated: AssetAccount) {
        guard let idx = accounts.firstIndex(where: { $0.id == updated.id }) else { return }
        var clean = updated
        clean.name = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.name.isEmpty else { return }
        clean.balance = (updated.balance * 100).rounded() / 100
        accounts[idx] = clean
        save()
    }

    func adjustAccountBalance(id: String, newBalance: Double) {
        guard let idx = accounts.firstIndex(where: { $0.id == id }) else { return }
        accounts[idx].balance = (newBalance * 100).rounded() / 100
        save()
    }

    func deleteAccount(id: String) {
        accounts.removeAll { $0.id == id }
        for i in transactions.indices {
            if transactions[i].accountId == id {
                transactions[i].accountId = nil
            }
            if transactions[i].refundAccountId == id {
                transactions[i].refundAccountId = nil
            }
        }
        for i in recurringRules.indices where recurringRules[i].accountId == id {
            recurringRules[i].accountId = nil
        }
        transfers.removeAll { $0.fromAccountId == id || $0.toAccountId == id }
        save()
    }

    func addTransfer(fromId: String, toId: String, amount: Double, note: String = "", date: Date = Date()) {
        guard fromId != toId, amount > 0 else { return }
        let rounded = (amount * 100).rounded() / 100
        if let fromIdx = accounts.firstIndex(where: { $0.id == fromId }) {
            accounts[fromIdx].balance = ((accounts[fromIdx].balance - rounded) * 100).rounded() / 100
        }
        if let toIdx = accounts.firstIndex(where: { $0.id == toId }) {
            accounts[toIdx].balance = ((accounts[toIdx].balance + rounded) * 100).rounded() / 100
        }
        let transfer = AccountTransfer(
            fromAccountId: fromId,
            toAccountId: toId,
            amount: rounded,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            date: date
        )
        transfers.insert(transfer, at: 0)
        transfers.sort { $0.date > $1.date }
        save()
    }

    func deleteTransfer(id: UUID) {
        guard let idx = transfers.firstIndex(where: { $0.id == id }) else { return }
        let transfer = transfers[idx]
        if let fromIdx = accounts.firstIndex(where: { $0.id == transfer.fromAccountId }) {
            accounts[fromIdx].balance = ((accounts[fromIdx].balance + transfer.amount) * 100).rounded() / 100
        }
        if let toIdx = accounts.firstIndex(where: { $0.id == transfer.toAccountId }) {
            accounts[toIdx].balance = ((accounts[toIdx].balance - transfer.amount) * 100).rounded() / 100
        }
        transfers.remove(at: idx)
        save()
    }

    private func applyAccountDelta(accountId: String?, type: TransactionType, amount: Double, multiplier: Double) {
        guard let accId = accountId,
              let idx = accounts.firstIndex(where: { $0.id == accId }) else { return }
        let signed = (type == .expense ? -amount : amount) * multiplier
        accounts[idx].balance = ((accounts[idx].balance + signed) * 100).rounded() / 100
    }

    private func applyTransactionAccountImpact(_ tx: Transaction, sign: Double) {
        applyAccountDelta(accountId: tx.accountId, type: tx.type, amount: tx.amount, multiplier: sign)
        if tx.effectiveRefunded > 0 {
            let refundTargetId = tx.refundAccountId ?? tx.accountId
            applyAccountDelta(accountId: refundTargetId, type: .income, amount: tx.effectiveRefunded, multiplier: sign)
        }
    }

    // MARK: - Transactions CRUD

    func addTransaction(_ transaction: Transaction) {
        transactions.append(transaction)
        transactions.sort { $0.date > $1.date }
        applyTransactionAccountImpact(transaction, sign: 1)
        save()
    }

    func updateTransaction(_ transaction: Transaction) {
        guard let index = transactions.firstIndex(where: { $0.id == transaction.id }) else { return }
        let old = transactions[index]
        applyTransactionAccountImpact(old, sign: -1)
        transactions[index] = transaction
        transactions.sort { $0.date > $1.date }
        applyTransactionAccountImpact(transaction, sign: 1)
        if let oldReceipt = old.receiptImageName, oldReceipt != transaction.receiptImageName {
            if !transactions.contains(where: { $0.receiptImageName == oldReceipt }) {
                ReceiptImageStore.deleteImage(named: oldReceipt)
            }
        }
        save()
    }

    func recordRefund(for id: UUID, refundedAmount: Double, refundAccountId: String?) {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        var updated = transactions[index]
        guard updated.type == .expense else { return }
        let clamped = min(updated.amount, (max(0, refundedAmount) * 100).rounded() / 100)
        updated.refundedAmount = clamped
        updated.refundAccountId = clamped > 0 ? (refundAccountId ?? updated.accountId) : nil
        updateTransaction(updated)
    }

    func deleteTransaction(id: UUID) {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        let old = transactions[index]
        applyTransactionAccountImpact(old, sign: -1)
        transactions.remove(at: index)
        if let oldReceipt = old.receiptImageName,
           !transactions.contains(where: { $0.receiptImageName == oldReceipt }) {
            ReceiptImageStore.deleteImage(named: oldReceipt)
        }
        save()
    }

    func clearAllTransactions() {
        for tx in transactions {
            ReceiptImageStore.deleteImage(named: tx.receiptImageName)
        }
        transactions.removeAll()
        save()
    }

    func importExternalTransactions(_ items: [Transaction], syncAccountBalances: Bool) -> Int {
        guard !items.isEmpty else { return 0 }
        transactions.append(contentsOf: items)
        transactions.sort { $0.date > $1.date }
        if syncAccountBalances {
            for tx in items {
                applyTransactionAccountImpact(tx, sign: 1)
            }
        }
        save()
        return items.count
    }

    // MARK: - Tags

    var allTags: [String] {
        var stats: [String: (count: Int, latest: Date)] = [:]
        for tx in transactions {
            for tag in tx.tags {
                if let cur = stats[tag] {
                    stats[tag] = (cur.count + 1, max(cur.latest, tx.date))
                } else {
                    stats[tag] = (1, tx.date)
                }
            }
        }
        return stats.sorted { lhs, rhs in
            if lhs.value.count != rhs.value.count {
                return lhs.value.count > rhs.value.count
            }
            return lhs.value.latest > rhs.value.latest
        }.map { $0.key }
    }

    struct TagStat: Identifiable {
        let tag: String
        let expense: Double
        let income: Double
        let count: Int
        var id: String { tag }
    }

    func tagStats(in list: [Transaction]) -> [TagStat] {
        var map: [String: (expense: Double, income: Double, count: Int)] = [:]
        for tx in list {
            for tag in tx.tags {
                var cur = map[tag] ?? (0, 0, 0)
                if tx.type == .expense {
                    cur.expense += tx.netAmount
                } else {
                    cur.income += tx.netAmount
                }
                cur.count += 1
                map[tag] = cur
            }
        }
        return map.map { TagStat(tag: $0.key, expense: $0.value.expense, income: $0.value.income, count: $0.value.count) }
            .sorted { ($0.expense + $0.income) > ($1.expense + $1.income) }
    }

    // MARK: - Frequent Note Chips

    func frequentNotes(for categoryId: String, limit: Int = 6) -> [String] {
        func rankedNotes(from list: [Transaction]) -> [String] {
            var stats: [String: (count: Int, latest: Date)] = [:]
            for tx in list {
                let n = tx.note.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !n.isEmpty, n.count <= 20 else { continue }
                if let existing = stats[n] {
                    stats[n] = (existing.count + 1, max(existing.latest, tx.date))
                } else {
                    stats[n] = (1, tx.date)
                }
            }
            return stats.sorted { lhs, rhs in
                if lhs.value.count != rhs.value.count {
                    return lhs.value.count > rhs.value.count
                }
                return lhs.value.latest > rhs.value.latest
            }.map { $0.key }
        }

        var result = rankedNotes(from: transactions.filter { $0.categoryId == categoryId })
        if result.count < limit {
            let global = rankedNotes(from: transactions)
            for note in global where !result.contains(note) {
                result.append(note)
                if result.count >= limit { break }
            }
        }
        return Array(result.prefix(limit))
    }

    // MARK: - Recurring Rules

    func addRecurringRule(_ rule: RecurringRule) {
        recurringRules.append(rule)
        save()
        processDueRecurringRules()
    }

    func toggleRecurringRule(id: UUID) {
        guard let idx = recurringRules.firstIndex(where: { $0.id == id }) else { return }
        recurringRules[idx].isEnabled.toggle()
        save()
    }

    func deleteRecurringRule(id: UUID) {
        recurringRules.removeAll { $0.id == id }
        save()
    }

    func triggerRecurringRuleNow(id: UUID) {
        guard let idx = recurringRules.firstIndex(where: { $0.id == id }) else { return }
        let rule = recurringRules[idx]
        let noteText = rule.title.isEmpty ? "周期账单" : rule.title
        let tx = Transaction(
            amount: rule.amount,
            type: rule.type,
            categoryId: rule.categoryId,
            accountId: rule.accountId,
            note: noteText,
            date: Date()
        )
        transactions.append(tx)
        transactions.sort { $0.date > $1.date }
        applyAccountDelta(accountId: rule.accountId, type: rule.type, amount: rule.amount, multiplier: 1)
        recurringRules[idx].lastGeneratedDate = Date()
        save()
    }

    func processDueRecurringRules() {
        let cal = Calendar.current
        let now = Date()
        let todayStart = cal.startOfDay(for: now)
        var addedCount = 0

        for idx in recurringRules.indices {
            let rule = recurringRules[idx]
            guard rule.isEnabled, rule.amount > 0 else { continue }

            guard let latestDue = mostRecentScheduledDate(for: rule, upTo: now, calendar: cal) else {
                continue
            }
            let dueStart = cal.startOfDay(for: latestDue)
            let createdStart = cal.startOfDay(for: rule.createdAt)

            guard dueStart >= createdStart, dueStart <= todayStart else { continue }

            if let lastGen = rule.lastGeneratedDate {
                let lastGenStart = cal.startOfDay(for: lastGen)
                if dueStart <= lastGenStart {
                    continue
                }
            }

            let noteText = rule.title.isEmpty ? "周期账单（自动）" : "\(rule.title)（自动）"
            let tx = Transaction(
                amount: rule.amount,
                type: rule.type,
                categoryId: rule.categoryId,
                accountId: rule.accountId,
                note: noteText,
                date: latestDue
            )
            transactions.append(tx)
            applyAccountDelta(accountId: rule.accountId, type: rule.type, amount: rule.amount, multiplier: 1)
            recurringRules[idx].lastGeneratedDate = latestDue
            addedCount += 1
        }

        if addedCount > 0 {
            transactions.sort { $0.date > $1.date }
            save()
            autoGeneratedNotice = "已自动入账 \(addedCount) 笔周期固定账单"
        }
    }

    private func mostRecentScheduledDate(for rule: RecurringRule, upTo now: Date, calendar: Calendar) -> Date? {
        switch rule.frequency {
        case .monthly:
            let day = min(max(rule.dayOfPeriod, 1), 28)
            var comps = calendar.dateComponents([.year, .month], from: now)
            comps.day = day
            comps.hour = 9
            comps.minute = 0
            guard let thisMonthDate = calendar.date(from: comps) else { return nil }
            if calendar.startOfDay(for: thisMonthDate) <= calendar.startOfDay(for: now) {
                return thisMonthDate
            } else {
                return calendar.date(byAdding: .month, value: -1, to: thisMonthDate)
            }

        case .weekly:
            let targetWeekday = min(max(rule.dayOfPeriod, 1), 7)
            let currentWeekday = calendar.component(.weekday, from: now)
            let diff = (currentWeekday - targetWeekday + 7) % 7
            guard let targetDay = calendar.date(byAdding: .day, value: -diff, to: calendar.startOfDay(for: now)) else {
                return nil
            }
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: targetDay)
        }
    }

    // MARK: - Categories

    func categories(for type: TransactionType) -> [Category] {
        categories.filter { $0.type == type }
    }

    func visibleCategories(for type: TransactionType) -> [Category] {
        let visible = categories.filter { $0.type == type && !$0.isHidden }
        return visible.isEmpty ? categories.filter { $0.type == type } : visible
    }

    func hiddenCategories(for type: TransactionType) -> [Category] {
        categories.filter { $0.type == type && $0.isHidden }
    }

    func category(for id: String, type: TransactionType) -> Category {
        if let found = categories.first(where: { $0.id == id }) {
            return found
        }
        let fallbackId = type == .expense ? "exp_other" : "inc_other"
        if let fallback = categories.first(where: { $0.id == fallbackId }) {
            return fallback
        }
        return Category(id: fallbackId, name: "其他", icon: "ellipsis.circle.fill", colorHex: "64748B", type: type)
    }

    func addCategory(
        name: String,
        icon: String,
        colorHex: String,
        type: TransactionType,
        monthlyBudget: Double = 0
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newCategory = Category(
            name: trimmed,
            icon: icon,
            colorHex: colorHex,
            type: type,
            isCustom: true,
            isHidden: false,
            monthlyBudget: max(0, monthlyBudget)
        )
        categories.append(newCategory)
        save()
    }

    func updateCategory(_ updated: Category) {
        guard let idx = categories.firstIndex(where: { $0.id == updated.id }) else { return }
        var clean = updated
        clean.name = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.name.isEmpty else { return }
        clean.monthlyBudget = max(0, updated.monthlyBudget)
        categories[idx] = clean
        save()
    }

    func toggleCategoryHidden(id: String) {
        guard let idx = categories.firstIndex(where: { $0.id == id }) else { return }
        let cat = categories[idx]
        if !cat.isHidden {
            let visibleCount = categories.filter { $0.type == cat.type && !$0.isHidden }.count
            guard visibleCount > 1 else { return }
        }
        categories[idx].isHidden.toggle()
        save()
    }

    func moveVisibleCategories(for type: TransactionType, from source: IndexSet, to destination: Int) {
        var visible = categories.filter { $0.type == type && !$0.isHidden }
        let hidden = categories.filter { $0.type == type && $0.isHidden }
        let others = categories.filter { $0.type != type }

        visible.move(fromOffsets: source, toOffset: destination)
        if type == .expense {
            categories = visible + hidden + others
        } else {
            categories = others + visible + hidden
        }
        save()
    }

    func deleteCategory(id: String) {
        guard let target = categories.first(where: { $0.id == id }), target.isCustom else { return }
        let fallbackId = target.type == .expense ? "exp_other" : "inc_other"
        for i in transactions.indices where transactions[i].categoryId == id {
            transactions[i].categoryId = fallbackId
        }
        for i in recurringRules.indices where recurringRules[i].categoryId == id {
            recurringRules[i].categoryId = fallbackId
        }
        categories.removeAll { $0.id == id }
        save()
    }

    // MARK: - Budget & Backup Reminder

    func setMonthlyBudget(_ value: Double) {
        monthlyBudget = max(0, value)
        save()
    }

    func markBackupCompleted() {
        lastBackupDate = Date()
        save()
    }

    func daysSinceLastBackup() -> Int? {
        guard let last = lastBackupDate else { return nil }
        return max(0, Calendar.current.dateComponents([.day], from: last, to: Date()).day ?? 0)
    }

    func needsBackupReminder(intervalDays: Int) -> Bool {
        guard intervalDays > 0, !transactions.isEmpty else { return false }
        if let days = daysSinceLastBackup() {
            return days >= intervalDays
        }
        return transactions.count >= 5
    }

    func remainingDailyBudget(forMonth monthDate: Date, spent: Double) -> Double? {
        guard monthlyBudget > 0 else { return nil }
        let calendar = Calendar.current
        let now = Date()
        guard calendar.isDate(monthDate, equalTo: now, toGranularity: .month),
              let range = calendar.range(of: .day, in: .month, for: now) else {
            return nil
        }
        let currentDay = calendar.component(.day, from: now)
        let remainingDays = max(1, range.count - currentDay + 1)
        let remaining = monthlyBudget - spent
        guard remaining > 0 else { return 0 }
        return remaining / Double(remainingDays)
    }

    // MARK: - Queries

    func transactions(inMonth monthDate: Date, searchText: String = "") -> [Transaction] {
        filteredTransactions(month: monthDate, searchText: searchText)
    }

    func filteredTransactions(
        month: Date?,
        searchText: String = "",
        type: TransactionType? = nil,
        categoryId: String? = nil,
        accountId: String? = nil,
        tag: String? = nil
    ) -> [Transaction] {
        let calendar = Calendar.current
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return transactions.filter { item in
            if let monthDate = month,
               !calendar.isDate(item.date, equalTo: monthDate, toGranularity: .month) {
                return false
            }
            if let type, item.type != type { return false }
            if let categoryId, item.categoryId != categoryId { return false }
            if let accountId, item.accountId != accountId { return false }
            if let tag, !item.tags.contains(tag) { return false }

            if query.isEmpty { return true }
            let catName = category(for: item.categoryId, type: item.type).name.lowercased()
            let accName = account(for: item.accountId)?.name.lowercased() ?? ""
            let tagsText = item.tags.joined(separator: " ").lowercased()
            return item.note.lowercased().contains(query)
                || catName.contains(query)
                || accName.contains(query)
                || tagsText.contains(query)
                || ("#\(tagsText)").contains(query)
        }
    }

    func transactions(inYear year: Int) -> [Transaction] {
        let calendar = Calendar.current
        return transactions.filter { calendar.component(.year, from: $0.date) == year }
    }

    func total(for type: TransactionType, in list: [Transaction]) -> Double {
        list.filter { $0.type == type }.reduce(0) { $0 + $1.netAmount }
    }

    struct DailyGroup: Identifiable {
        let date: Date
        let items: [Transaction]
        var id: Date { date }

        var expenseTotal: Double {
            items.filter { $0.type == .expense }.reduce(0) { $0 + $1.netAmount }
        }

        var incomeTotal: Double {
            items.filter { $0.type == .income }.reduce(0) { $0 + $1.netAmount }
        }
    }

    func groupedByDay(_ list: [Transaction]) -> [DailyGroup] {
        let calendar = Calendar.current
        let dict = Dictionary(grouping: list) { calendar.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { day in
            let items = (dict[day] ?? []).sorted { $0.date > $1.date }
            return DailyGroup(date: day, items: items)
        }
    }

    // MARK: - Export & Import

    func generateCSV() -> String {
        var lines: [String] = ["\u{FEFF}日期,类型,分类,账户,金额,已退款,净金额,标签,备注"]
        let sorted = transactions.sorted { $0.date > $1.date }
        for item in sorted {
            let dateStr = Formatters.csvDateFormatter.string(from: item.date)
            let typeStr = item.type.title
            let catStr = escapeCSV(category(for: item.categoryId, type: item.type).name)
            let accStr = escapeCSV(account(for: item.accountId)?.name ?? "")
            let amountStr = String(format: "%.2f", item.amount)
            let refundStr = item.hasRefund ? String(format: "%.2f", item.effectiveRefunded) : ""
            let netStr = String(format: "%.2f", item.netAmount)
            let tagStr = escapeCSV(item.tags.map { "#\($0)" }.joined(separator: " "))
            let noteStr = escapeCSV(item.note)
            lines.append("\(dateStr),\(typeStr),\(catStr),\(accStr),\(amountStr),\(refundStr),\(netStr),\(tagStr),\(noteStr)")
        }
        return lines.joined(separator: "\n")
    }

    private func escapeCSV(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r") {
            let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return field
    }

    func generateBackupJSON() -> String {
        let payload = BackupPayload(
            version: 5,
            exportedAt: Date(),
            monthlyBudget: monthlyBudget,
            categories: categories,
            transactions: transactions,
            recurringRules: recurringRules,
            accounts: accounts,
            transfers: transfers,
            lastBackupDate: Date()
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(payload),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    func importBackupJSON(from data: Data, replaceExisting: Bool) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(BackupPayload.self, from: data)

        if replaceExisting {
            self.monthlyBudget = max(0, payload.monthlyBudget)
            self.categories = payload.categories.isEmpty ? Category.allDefaults : payload.categories
            self.transactions = payload.transactions.sorted { $0.date > $1.date }
            self.recurringRules = payload.recurringRules
            self.accounts = payload.accounts
            self.transfers = payload.transfers.sorted { $0.date > $1.date }
            save()
            return payload.transactions.count
        } else {
            let existingCatIds = Set(categories.map { $0.id })
            for cat in payload.categories where !existingCatIds.contains(cat.id) {
                categories.append(cat)
            }
            let existingAccIds = Set(accounts.map { $0.id })
            for acc in payload.accounts where !existingAccIds.contains(acc.id) {
                accounts.append(acc)
            }
            let existingRuleIds = Set(recurringRules.map { $0.id })
            for rule in payload.recurringRules where !existingRuleIds.contains(rule.id) {
                recurringRules.append(rule)
            }
            let existingTransferIds = Set(transfers.map { $0.id })
            for tr in payload.transfers where !existingTransferIds.contains(tr.id) {
                transfers.append(tr)
            }
            transfers.sort { $0.date > $1.date }

            let existingTxIds = Set(transactions.map { $0.id })
            let newItems = payload.transactions.filter { !existingTxIds.contains($0.id) }
            transactions.append(contentsOf: newItems)
            transactions.sort { $0.date > $1.date }
            if monthlyBudget == 0 && payload.monthlyBudget > 0 {
                monthlyBudget = payload.monthlyBudget
            }
            save()
            return newItems.count
        }
    }
}
