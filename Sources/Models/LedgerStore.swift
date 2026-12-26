import Foundation
import SwiftUI

@MainActor
final class LedgerStore: ObservableObject {
    @Published var transactions: [Transaction] = []
    @Published var categories: [Category] = Category.allDefaults
    @Published var monthlyBudget: Double = 0

    private let fileURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.fileURL = docs.appendingPathComponent("qingjizhang_data.json")
        load()
    }

    // MARK: - Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            categories = Category.allDefaults
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let payload = try decoder.decode(BackupPayload.self, from: data)
            self.monthlyBudget = max(0, payload.monthlyBudget)
            self.categories = payload.categories.isEmpty ? Category.allDefaults : payload.categories
            self.transactions = payload.transactions.sorted { $0.date > $1.date }
        } catch {
            self.categories = Category.allDefaults
        }
    }

    private func save() {
        let payload = BackupPayload(
            version: 1,
            exportedAt: Date(),
            monthlyBudget: monthlyBudget,
            categories: categories,
            transactions: transactions
        )
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(payload)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Keep running safely if disk write fails
        }
    }

    // MARK: - Transactions CRUD

    func addTransaction(_ transaction: Transaction) {
        transactions.append(transaction)
        transactions.sort { $0.date > $1.date }
        save()
    }

    func updateTransaction(_ transaction: Transaction) {
        guard let index = transactions.firstIndex(where: { $0.id == transaction.id }) else { return }
        transactions[index] = transaction
        transactions.sort { $0.date > $1.date }
        save()
    }

    func deleteTransaction(id: UUID) {
        transactions.removeAll { $0.id == id }
        save()
    }

    func clearAllTransactions() {
        transactions.removeAll()
        save()
    }

    // MARK: - Categories

    func categories(for type: TransactionType) -> [Category] {
        categories.filter { $0.type == type }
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

    func addCategory(name: String, icon: String, colorHex: String, type: TransactionType) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newCategory = Category(
            name: trimmed,
            icon: icon,
            colorHex: colorHex,
            type: type,
            isCustom: true
        )
        categories.append(newCategory)
        save()
    }

    func deleteCategory(id: String) {
        guard let target = categories.first(where: { $0.id == id }), target.isCustom else { return }
        let fallbackId = target.type == .expense ? "exp_other" : "inc_other"
        for i in transactions.indices where transactions[i].categoryId == id {
            transactions[i].categoryId = fallbackId
        }
        categories.removeAll { $0.id == id }
        save()
    }

    // MARK: - Budget

    func setMonthlyBudget(_ value: Double) {
        monthlyBudget = max(0, value)
        save()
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
        let calendar = Calendar.current
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return transactions.filter { item in
            guard calendar.isDate(item.date, equalTo: monthDate, toGranularity: .month) else {
                return false
            }
            if query.isEmpty { return true }
            let catName = category(for: item.categoryId, type: item.type).name.lowercased()
            return item.note.lowercased().contains(query) || catName.contains(query)
        }
    }

    func transactions(inYear year: Int) -> [Transaction] {
        let calendar = Calendar.current
        return transactions.filter { calendar.component(.year, from: $0.date) == year }
    }

    func total(for type: TransactionType, in list: [Transaction]) -> Double {
        list.filter { $0.type == type }.reduce(0) { $0 + $1.amount }
    }

    struct DailyGroup: Identifiable {
        let date: Date
        let items: [Transaction]
        var id: Date { date }

        var expenseTotal: Double {
            items.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
        }

        var incomeTotal: Double {
            items.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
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
        var lines: [String] = ["\u{FEFF}日期,类型,分类,金额,备注"]
        let sorted = transactions.sorted { $0.date > $1.date }
        for item in sorted {
            let dateStr = Formatters.csvDateFormatter.string(from: item.date)
            let typeStr = item.type.title
            let catStr = escapeCSV(category(for: item.categoryId, type: item.type).name)
            let amountStr = String(format: "%.2f", item.amount)
            let noteStr = escapeCSV(item.note)
            lines.append("\(dateStr),\(typeStr),\(catStr),\(amountStr),\(noteStr)")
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
            version: 1,
            exportedAt: Date(),
            monthlyBudget: monthlyBudget,
            categories: categories,
            transactions: transactions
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
            save()
            return payload.transactions.count
        } else {
            // Merge categories without duplicates
            let existingCatIds = Set(categories.map { $0.id })
            for cat in payload.categories where !existingCatIds.contains(cat.id) {
                categories.append(cat)
            }
            // Merge transactions by UUID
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
