import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum TransactionType: String, Codable, CaseIterable, Identifiable {
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: return "支出"
        case .income: return "收入"
        }
    }

    var sign: String {
        switch self {
        case .expense: return "-"
        case .income: return "+"
        }
    }
}

enum AccountKind: String, Codable, CaseIterable, Identifiable {
    case ewallet
    case bank
    case investment
    case credit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ewallet: return "电子钱包"
        case .bank: return "银行储蓄"
        case .investment: return "理财投资"
        case .credit: return "信用/负债"
        }
    }

    var defaultIcon: String {
        switch self {
        case .ewallet: return "yensign.circle.fill"
        case .bank: return "creditcard.fill"
        case .investment: return "chart.line.uptrend.xyaxis"
        case .credit: return "banknote.fill"
        }
    }
}

struct AssetAccount: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var kind: AccountKind
    var icon: String
    var colorHex: String
    var balance: Double
    var includeInTotal: Bool

    init(
        id: String = UUID().uuidString,
        name: String,
        kind: AccountKind = .bank,
        icon: String = "creditcard.fill",
        colorHex: String = "2563EB",
        balance: Double = 0,
        includeInTotal: Bool = true
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.icon = icon
        self.colorHex = colorHex
        self.balance = (balance * 100).rounded() / 100
        self.includeInTotal = includeInTotal
    }

    enum CodingKeys: String, CodingKey {
        case id, name, kind, icon, colorHex, balance, includeInTotal
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.kind = try container.decodeIfPresent(AccountKind.self, forKey: .kind) ?? .bank
        self.icon = try container.decodeIfPresent(String.self, forKey: .icon) ?? "creditcard.fill"
        self.colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "2563EB"
        self.balance = try container.decodeIfPresent(Double.self, forKey: .balance) ?? 0
        self.includeInTotal = try container.decodeIfPresent(Bool.self, forKey: .includeInTotal) ?? true
    }

    var color: Color {
        Color(hex: colorHex)
    }

    static let defaultAccounts: [AssetAccount] = [
        AssetAccount(id: "acc_wechat", name: "微信", kind: .ewallet, icon: "message.fill", colorHex: "10B981", balance: 0),
        AssetAccount(id: "acc_alipay", name: "支付宝", kind: .ewallet, icon: "yensign.circle.fill", colorHex: "2563EB", balance: 0),
        AssetAccount(id: "acc_bank", name: "银行卡", kind: .bank, icon: "creditcard.fill", colorHex: "6366F1", balance: 0)
    ]

    static let selectableIcons: [String] = [
        "message.fill", "yensign.circle.fill", "creditcard.fill", "building.columns.fill",
        "wallet.pass.fill", "banknote.fill", "chart.line.uptrend.xyaxis", "dollarsign.circle.fill",
        "iphone", "qrcode", "bag.fill", "briefcase.fill",
        "lock.shield.fill", "star.fill", "giftcard.fill", "tray.full.fill"
    ]
}

struct AccountTransfer: Identifiable, Codable, Hashable {
    let id: UUID
    var fromAccountId: String
    var toAccountId: String
    var amount: Double
    var note: String
    var date: Date

    init(
        id: UUID = UUID(),
        fromAccountId: String,
        toAccountId: String,
        amount: Double,
        note: String = "",
        date: Date = Date()
    ) {
        self.id = id
        self.fromAccountId = fromAccountId
        self.toAccountId = toAccountId
        self.amount = (amount * 100).rounded() / 100
        self.note = note
        self.date = date
    }
}

struct Category: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var icon: String
    var colorHex: String
    var type: TransactionType
    var isCustom: Bool
    var isHidden: Bool
    var monthlyBudget: Double

    init(
        id: String = UUID().uuidString,
        name: String,
        icon: String,
        colorHex: String,
        type: TransactionType,
        isCustom: Bool = false,
        isHidden: Bool = false,
        monthlyBudget: Double = 0
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.type = type
        self.isCustom = isCustom
        self.isHidden = isHidden
        self.monthlyBudget = max(0, monthlyBudget)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, icon, colorHex, type, isCustom, isHidden, monthlyBudget
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.icon = try container.decode(String.self, forKey: .icon)
        self.colorHex = try container.decode(String.self, forKey: .colorHex)
        self.type = try container.decode(TransactionType.self, forKey: .type)
        self.isCustom = try container.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
        self.isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        self.monthlyBudget = max(0, try container.decodeIfPresent(Double.self, forKey: .monthlyBudget) ?? 0)
    }

    var color: Color {
        Color(hex: colorHex)
    }

    static let allowanceIncomeCategory = Category(
        id: "inc_allowance",
        name: "生活费",
        icon: "wallet.pass.fill",
        colorHex: "14B8A6",
        type: .income
    )

    static let defaultExpenseCategories: [Category] = [
        Category(id: "exp_food", name: "餐饮", icon: "fork.knife", colorHex: "F97316", type: .expense),
        Category(id: "exp_transport", name: "交通", icon: "tram.fill", colorHex: "3B82F6", type: .expense),
        Category(id: "exp_shopping", name: "购物", icon: "bag.fill", colorHex: "EC4899", type: .expense),
        Category(id: "exp_daily", name: "日用", icon: "basket.fill", colorHex: "14B8A6", type: .expense),
        Category(id: "exp_home", name: "居家", icon: "house.fill", colorHex: "6366F1", type: .expense),
        Category(id: "exp_fun", name: "娱乐", icon: "gamecontroller.fill", colorHex: "A855F7", type: .expense),
        Category(id: "exp_health", name: "医疗", icon: "cross.case.fill", colorHex: "EF4444", type: .expense),
        Category(id: "exp_study", name: "学习", icon: "book.fill", colorHex: "0EA5E9", type: .expense),
        Category(id: "exp_clothes", name: "服饰", icon: "tshirt.fill", colorHex: "F43F5E", type: .expense),
        Category(id: "exp_social", name: "人情", icon: "gift.fill", colorHex: "EAB308", type: .expense),
        Category(id: "exp_telecom", name: "通讯", icon: "phone.fill", colorHex: "10B981", type: .expense),
        Category(id: "exp_other", name: "其他", icon: "ellipsis.circle.fill", colorHex: "64748B", type: .expense)
    ]

    static let defaultIncomeCategories: [Category] = [
        Category(id: "inc_salary", name: "工资", icon: "banknote.fill", colorHex: "10B981", type: .income),
        allowanceIncomeCategory,
        Category(id: "inc_bonus", name: "奖金", icon: "sparkles", colorHex: "F59E0B", type: .income),
        Category(id: "inc_invest", name: "理财", icon: "chart.line.uptrend.xyaxis", colorHex: "3B82F6", type: .income),
        Category(id: "inc_parttime", name: "兼职", icon: "briefcase.fill", colorHex: "8B5CF6", type: .income),
        Category(id: "inc_reimburse", name: "报销", icon: "doc.text.fill", colorHex: "06B6D4", type: .income),
        Category(id: "inc_gift", name: "礼金", icon: "envelope.fill", colorHex: "EC4899", type: .income),
        Category(id: "inc_other", name: "其他", icon: "plus.circle.fill", colorHex: "64748B", type: .income)
    ]

    static let allDefaults: [Category] = defaultExpenseCategories + defaultIncomeCategories

    static let selectableIcons: [String] = [
        "fork.knife", "cup.and.saucer.fill", "tram.fill", "car.fill",
        "bag.fill", "cart.fill", "basket.fill", "house.fill",
        "bolt.fill", "wifi", "gamecontroller.fill", "film.fill",
        "music.note", "cross.case.fill", "pills.fill", "book.fill",
        "graduationcap.fill", "tshirt.fill", "gift.fill", "pawprint.fill",
        "airplane", "dumbbell.fill", "phone.fill", "creditcard.fill",
        "wallet.pass.fill", "banknote.fill", "sparkles", "chart.line.uptrend.xyaxis",
        "briefcase.fill", "doc.text.fill", "envelope.fill", "star.fill"
    ]

    static let selectableColors: [String] = [
        "2563EB", "0EA5E9", "14B8A6", "10B981",
        "84CC16", "EAB308", "F97316", "EF4444",
        "F43F5E", "EC4899", "A855F7", "6366F1",
        "64748B"
    ]
}

struct Transaction: Identifiable, Codable, Hashable {
    let id: UUID
    var amount: Double
    var type: TransactionType
    var categoryId: String
    var accountId: String?
    var note: String
    var date: Date
    var refundedAmount: Double
    var refundAccountId: String?
    var tags: [String]
    var receiptImageName: String?
    var externalOrderId: String?

    init(
        id: UUID = UUID(),
        amount: Double,
        type: TransactionType,
        categoryId: String,
        accountId: String? = nil,
        note: String = "",
        date: Date = Date(),
        refundedAmount: Double = 0,
        refundAccountId: String? = nil,
        tags: [String] = [],
        receiptImageName: String? = nil,
        externalOrderId: String? = nil
    ) {
        self.id = id
        self.amount = (max(0, amount) * 100).rounded() / 100
        self.type = type
        self.categoryId = categoryId
        self.accountId = accountId
        self.note = note
        self.date = date
        self.refundedAmount = type == .expense ? min(self.amount, (max(0, refundedAmount) * 100).rounded() / 100) : 0
        self.refundAccountId = self.refundedAmount > 0 ? refundAccountId : nil
        self.tags = Transaction.normalizeTags(tags)
        self.receiptImageName = receiptImageName
        self.externalOrderId = externalOrderId
    }

    enum CodingKeys: String, CodingKey {
        case id, amount, type, categoryId, accountId, note, date
        case refundedAmount, refundAccountId, tags, receiptImageName, externalOrderId
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        let rawAmount = try container.decode(Double.self, forKey: .amount)
        self.amount = (max(0, rawAmount) * 100).rounded() / 100
        self.type = try container.decode(TransactionType.self, forKey: .type)
        self.categoryId = try container.decode(String.self, forKey: .categoryId)
        self.accountId = try container.decodeIfPresent(String.self, forKey: .accountId)
        self.note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        self.date = try container.decode(Date.self, forKey: .date)
        let rawRefund = try container.decodeIfPresent(Double.self, forKey: .refundedAmount) ?? 0
        self.refundedAmount = self.type == .expense ? min(self.amount, (max(0, rawRefund) * 100).rounded() / 100) : 0
        self.refundAccountId = try container.decodeIfPresent(String.self, forKey: .refundAccountId)
        let rawTags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        self.tags = Transaction.normalizeTags(rawTags)
        self.receiptImageName = try container.decodeIfPresent(String.self, forKey: .receiptImageName)
        self.externalOrderId = try container.decodeIfPresent(String.self, forKey: .externalOrderId)
    }

    var effectiveRefunded: Double {
        type == .expense ? min(max(0, refundedAmount), amount) : 0
    }

    var netAmount: Double {
        max(0, ((amount - effectiveRefunded) * 100).rounded() / 100)
    }

    var hasRefund: Bool {
        effectiveRefunded > 0.001
    }

    var isFullyRefunded: Bool {
        type == .expense && effectiveRefunded >= amount - 0.001 && amount > 0
    }

    static func normalizeTags(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in raw {
            var clean = item.trimmingCharacters(in: .whitespacesAndNewlines)
            while clean.hasPrefix("#") {
                clean.removeFirst()
            }
            clean = clean.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.count > 16 {
                clean = String(clean.prefix(16))
            }
            guard !clean.isEmpty, !seen.contains(clean) else { continue }
            seen.insert(clean)
            result.append(clean)
        }
        return result
    }
}

enum ReceiptImageStore {
    static var directoryURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("receipts", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func saveCompressed(imageData: Data) -> String? {
        guard let image = UIImage(data: imageData) else { return nil }
        let maxDim: CGFloat = 1200
        let size = image.size
        let targetImage: UIImage
        if max(size.width, size.height) > maxDim, size.width > 0, size.height > 0 {
            let scale = maxDim / max(size.width, size.height)
            let newSize = CGSize(width: size.width * scale, height: size.height * scale)
            let renderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            targetImage = image
        }
        guard let jpeg = targetImage.jpegData(compressionQuality: 0.68) else { return nil }
        let filename = "\(UUID().uuidString).jpg"
        let url = directoryURL.appendingPathComponent(filename)
        do {
            try jpeg.write(to: url, options: [.atomic])
            return filename
        } catch {
            return nil
        }
    }

    static func loadImage(named filename: String?) -> UIImage? {
        guard let filename, !filename.isEmpty else { return nil }
        let url = directoryURL.appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    static func deleteImage(named filename: String?) {
        guard let filename, !filename.isEmpty else { return }
        let url = directoryURL.appendingPathComponent(filename)
        try? FileManager.default.removeItem(at: url)
    }
}

enum RecurringFrequency: String, Codable, CaseIterable, Identifiable {
    case monthly
    case weekly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monthly: return "每月"
        case .weekly: return "每周"
        }
    }
}

struct RecurringRule: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var amount: Double
    var type: TransactionType
    var categoryId: String
    var accountId: String?
    var frequency: RecurringFrequency
    var dayOfPeriod: Int
    var isEnabled: Bool
    var createdAt: Date
    var lastGeneratedDate: Date?

    init(
        id: UUID = UUID(),
        title: String,
        amount: Double,
        type: TransactionType,
        categoryId: String,
        accountId: String? = nil,
        frequency: RecurringFrequency = .monthly,
        dayOfPeriod: Int = 1,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        lastGeneratedDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.type = type
        self.categoryId = categoryId
        self.accountId = accountId
        self.frequency = frequency
        self.dayOfPeriod = dayOfPeriod
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.lastGeneratedDate = lastGeneratedDate
    }

    enum CodingKeys: String, CodingKey {
        case id, title, amount, type, categoryId, accountId, frequency, dayOfPeriod, isEnabled, createdAt, lastGeneratedDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.amount = try container.decode(Double.self, forKey: .amount)
        self.type = try container.decode(TransactionType.self, forKey: .type)
        self.categoryId = try container.decode(String.self, forKey: .categoryId)
        self.accountId = try container.decodeIfPresent(String.self, forKey: .accountId)
        self.frequency = try container.decodeIfPresent(RecurringFrequency.self, forKey: .frequency) ?? .monthly
        self.dayOfPeriod = try container.decodeIfPresent(Int.self, forKey: .dayOfPeriod) ?? 1
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.lastGeneratedDate = try container.decodeIfPresent(Date.self, forKey: .lastGeneratedDate)
    }

    var scheduleDescription: String {
        switch frequency {
        case .monthly:
            return "每月 \(dayOfPeriod) 日"
        case .weekly:
            return "每\(Formatters.weekdayName(for: dayOfPeriod))"
        }
    }
}

struct BackupPayload: Codable {
    var version: Int
    var exportedAt: Date
    var monthlyBudget: Double
    var categories: [Category]
    var transactions: [Transaction]
    var recurringRules: [RecurringRule]
    var accounts: [AssetAccount]
    var transfers: [AccountTransfer]
    var lastBackupDate: Date?

    init(
        version: Int = 5,
        exportedAt: Date = Date(),
        monthlyBudget: Double = 0,
        categories: [Category] = Category.allDefaults,
        transactions: [Transaction] = [],
        recurringRules: [RecurringRule] = [],
        accounts: [AssetAccount] = AssetAccount.defaultAccounts,
        transfers: [AccountTransfer] = [],
        lastBackupDate: Date? = nil
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.monthlyBudget = monthlyBudget
        self.categories = categories
        self.transactions = transactions
        self.recurringRules = recurringRules
        self.accounts = accounts
        self.transfers = transfers
        self.lastBackupDate = lastBackupDate
    }

    enum CodingKeys: String, CodingKey {
        case version, exportedAt, monthlyBudget, categories, transactions, recurringRules, accounts, transfers, lastBackupDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedVersion = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        self.version = decodedVersion
        self.exportedAt = try container.decodeIfPresent(Date.self, forKey: .exportedAt) ?? Date()
        self.monthlyBudget = try container.decodeIfPresent(Double.self, forKey: .monthlyBudget) ?? 0
        self.categories = try container.decodeIfPresent([Category].self, forKey: .categories) ?? Category.allDefaults
        self.transactions = try container.decodeIfPresent([Transaction].self, forKey: .transactions) ?? []
        self.recurringRules = try container.decodeIfPresent([RecurringRule].self, forKey: .recurringRules) ?? []
        if let decodedAccounts = try container.decodeIfPresent([AssetAccount].self, forKey: .accounts) {
            self.accounts = decodedAccounts
        } else {
            self.accounts = AssetAccount.defaultAccounts
        }
        self.transfers = try container.decodeIfPresent([AccountTransfer].self, forKey: .transfers) ?? []
        self.lastBackupDate = try container.decodeIfPresent(Date.self, forKey: .lastBackupDate)
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum ThemeStyle: String, CaseIterable, Identifiable {
    case immersive
    case classic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .immersive: return "沉浸换肤"
        case .classic: return "经典纯色"
        }
    }

    var subtitle: String {
        switch self {
        case .immersive: return "渐变总览卡 · 按钮与柔和页底全站联动"
        case .classic: return "v1.4.0 极简纯白/深灰底色 · 强调色点缀"
        }
    }
}

enum ThemeColorOption: String, CaseIterable, Identifiable {
    case blue
    case teal
    case green
    case amber
    case yellow
    case rose
    case slate

    var id: String { rawValue }

    static let classicColors: [ThemeColorOption] = [.blue, .green, .yellow, .slate]

    static func resolved(raw: String, style: ThemeStyle) -> ThemeColorOption {
        let opt = ThemeColorOption(rawValue: raw) ?? .blue
        if style == .classic && !classicColors.contains(opt) {
            return .blue
        }
        return opt
    }

    func effectivePageBackground(style: ThemeStyle) -> Color {
        style == .immersive ? pageBackground : Color(.systemGroupedBackground)
    }

    var title: String {
        switch self {
        case .blue: return "经典蓝"
        case .teal: return "松石绿"
        case .green: return "森林绿"
        case .amber: return "暖琥珀"
        case .yellow: return "阳光黄"
        case .rose: return "珊瑚红"
        case .slate: return "极简墨"
        }
    }

    var usesDarkForeground: Bool {
        self == .yellow
    }

    var onButtonColor: Color {
        usesDarkForeground ? Color(hex: "1C1917") : Color.white
    }

    var heroPrimaryText: Color {
        usesDarkForeground ? Color(hex: "1C1917") : Color.white
    }

    var heroSecondaryText: Color {
        usesDarkForeground ? Color(hex: "1C1917").opacity(0.72) : Color.white.opacity(0.78)
    }

    var heroSubtleSurface: Color {
        usesDarkForeground ? Color(hex: "1C1917").opacity(0.11) : Color.white.opacity(0.20)
    }

    var heroActiveSurface: Color {
        usesDarkForeground ? Color(hex: "1C1917").opacity(0.18) : Color.white.opacity(0.30)
    }

    var heroDivider: Color {
        usesDarkForeground ? Color(hex: "1C1917").opacity(0.16) : Color.white.opacity(0.22)
    }

    var heroAlertText: Color {
        usesDarkForeground ? Color(hex: "B91C1C") : Color(hex: "FDE68A")
    }

    var heroOverBudgetColor: Color {
        usesDarkForeground ? Color(hex: "DC2626") : Color(hex: "FCA5A5")
    }

    var heroProgressTrack: Color {
        usesDarkForeground ? Color(hex: "1C1917").opacity(0.16) : Color.white.opacity(0.24)
    }

    var heroProgressFill: Color {
        usesDarkForeground ? Color(hex: "1C1917") : Color.white
    }

    private static func adaptiveColor(lightHex: String, darkHex: String) -> Color {
        Color(uiColor: UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? darkHex : lightHex
            return UIColor(Color(hex: hex))
        })
    }

    var color: Color {
        switch self {
        case .blue:   return Self.adaptiveColor(lightHex: "2563EB", darkHex: "60A5FA")
        case .teal:   return Self.adaptiveColor(lightHex: "0D9488", darkHex: "2DD4BF")
        case .green:  return Self.adaptiveColor(lightHex: "16A34A", darkHex: "4ADE80")
        case .amber:  return Self.adaptiveColor(lightHex: "D97706", darkHex: "FBBF24")
        case .yellow: return Self.adaptiveColor(lightHex: "CA8A04", darkHex: "FACC15")
        case .rose:   return Self.adaptiveColor(lightHex: "E11D48", darkHex: "FB7185")
        case .slate:  return Self.adaptiveColor(lightHex: "334155", darkHex: "94A3B8")
        }
    }

    var buttonColor: Color {
        switch self {
        case .blue:   return Self.adaptiveColor(lightHex: "2563EB", darkHex: "2563EB")
        case .teal:   return Self.adaptiveColor(lightHex: "0D9488", darkHex: "0F766E")
        case .green:  return Self.adaptiveColor(lightHex: "16A34A", darkHex: "15803D")
        case .amber:  return Self.adaptiveColor(lightHex: "D97706", darkHex: "B45309")
        case .yellow: return Self.adaptiveColor(lightHex: "FACC15", darkHex: "EAB308")
        case .rose:   return Self.adaptiveColor(lightHex: "E11D48", darkHex: "BE123C")
        case .slate:  return Self.adaptiveColor(lightHex: "334155", darkHex: "475569")
        }
    }

    var heroGradient: LinearGradient {
        let start: Color
        let end: Color
        switch self {
        case .blue:
            start = Self.adaptiveColor(lightHex: "2563EB", darkHex: "1D4ED8")
            end = Self.adaptiveColor(lightHex: "1E40AF", darkHex: "172554")
        case .teal:
            start = Self.adaptiveColor(lightHex: "0D9488", darkHex: "0F766E")
            end = Self.adaptiveColor(lightHex: "115E59", darkHex: "042F2E")
        case .green:
            start = Self.adaptiveColor(lightHex: "16A34A", darkHex: "15803D")
            end = Self.adaptiveColor(lightHex: "166534", darkHex: "052E16")
        case .amber:
            start = Self.adaptiveColor(lightHex: "D97706", darkHex: "B45309")
            end = Self.adaptiveColor(lightHex: "B45309", darkHex: "78350F")
        case .yellow:
            start = Self.adaptiveColor(lightHex: "FDE047", darkHex: "FACC15")
            end = Self.adaptiveColor(lightHex: "FACC15", darkHex: "CA8A04")
        case .rose:
            start = Self.adaptiveColor(lightHex: "E11D48", darkHex: "BE123C")
            end = Self.adaptiveColor(lightHex: "9F1239", darkHex: "4C0519")
        case .slate:
            start = Self.adaptiveColor(lightHex: "334155", darkHex: "334155")
            end = Self.adaptiveColor(lightHex: "1E293B", darkHex: "0F172A")
        }
        return LinearGradient(colors: [start, end], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var pageBackground: Color {
        switch self {
        case .blue:   return Self.adaptiveColor(lightHex: "EEF3FC", darkHex: "090D16")
        case .teal:   return Self.adaptiveColor(lightHex: "ECF7F6", darkHex: "071212")
        case .green:  return Self.adaptiveColor(lightHex: "EDF7F0", darkHex: "08120B")
        case .amber:  return Self.adaptiveColor(lightHex: "FAF4EB", darkHex: "130E08")
        case .yellow: return Self.adaptiveColor(lightHex: "FEFCE8", darkHex: "141208")
        case .rose:   return Self.adaptiveColor(lightHex: "FBF0F2", darkHex: "14090D")
        case .slate:  return Self.adaptiveColor(lightHex: "EFF1F5", darkHex: "0B0D11")
        }
    }

    var shadowColor: Color {
        buttonColor.opacity(usesDarkForeground ? 0.28 : 0.32)
    }

    var swatchHex: String {
        switch self {
        case .blue: return "2563EB"
        case .teal: return "0D9488"
        case .green: return "16A34A"
        case .amber: return "D97706"
        case .yellow: return "FACC15"
        case .rose: return "E11D48"
        case .slate: return "334155"
        }
    }
}

enum BackupReminderInterval: Int, CaseIterable, Identifiable {
    case off = 0
    case weekly = 7
    case biweekly = 14
    case monthly = 30

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .off: return "关闭"
        case .weekly: return "每 7 天"
        case .biweekly: return "每 14 天"
        case .monthly: return "每 30 天"
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
        } else {
            r = 0.39
            g = 0.45
            b = 0.55
        }
        self.init(red: r, green: g, blue: b)
    }
}

enum Formatters {
    private static let cnLocale = Locale(identifier: "zh_CN")

    static let amountFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        f.groupingSeparator = ","
        return f
    }()

    static let compactAmountFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        f.groupingSeparator = ""
        return f
    }()

    static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = cnLocale
        f.dateFormat = "yyyy年M月"
        return f
    }()

    static let dayHeaderFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = cnLocale
        f.dateFormat = "M月d日 EEEE"
        return f
    }()

    static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = cnLocale
        f.dateFormat = "M月d日"
        return f
    }()

    static let fullDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = cnLocale
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = cnLocale
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = cnLocale
        f.dateFormat = "HH:mm"
        return f
    }()

    static let csvDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    static let filenameDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd"
        return f
    }()

    static func weekdayName(for weekday: Int) -> String {
        switch weekday {
        case 1: return "周日"
        case 2: return "周一"
        case 3: return "周二"
        case 4: return "周三"
        case 5: return "周四"
        case 6: return "周五"
        case 7: return "周六"
        default: return "周一"
        }
    }

    static func currency(_ value: Double) -> String {
        let formatted = amountFormatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))
        return value < 0 ? "-¥\(formatted)" : "¥\(formatted)"
    }

    static func maskedCurrency(_ value: Double, isHidden: Bool) -> String {
        isHidden ? "****" : currency(value)
    }

    static func compactCurrency(_ value: Double) -> String {
        if value >= 10000 {
            return String(format: "%.1fw", value / 10000)
        } else if value >= 1000 {
            return String(format: "%.0f", value)
        } else if value == floor(value) {
            return String(format: "%.0f", value)
        } else {
            return String(format: "%.1f", value)
        }
    }

    static func signedCurrency(_ value: Double, type: TransactionType) -> String {
        let formatted = amountFormatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))
        return "\(type.sign)¥\(formatted)"
    }

    static func maskedSignedCurrency(_ value: Double, type: TransactionType, isHidden: Bool) -> String {
        isHidden ? "****" : signedCurrency(value, type: type)
    }

    static func plainAmount(_ value: Double) -> String {
        compactAmountFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }
}

struct TextExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText, .json, .plainText] }

    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents,
           let content = String(data: data, encoding: .utf8) {
            self.text = content
        } else {
            self.text = ""
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = Data(text.utf8)
        return FileWrapper(regularFileWithContents: data)
    }
}
