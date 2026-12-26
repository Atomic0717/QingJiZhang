import SwiftUI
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

struct Category: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var icon: String
    var colorHex: String
    var type: TransactionType
    var isCustom: Bool

    init(
        id: String = UUID().uuidString,
        name: String,
        icon: String,
        colorHex: String,
        type: TransactionType,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.type = type
        self.isCustom = isCustom
    }

    var color: Color {
        Color(hex: colorHex)
    }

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
        "banknote.fill", "sparkles", "chart.line.uptrend.xyaxis", "briefcase.fill",
        "doc.text.fill", "envelope.fill", "heart.fill", "star.fill"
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
    var note: String
    var date: Date

    init(
        id: UUID = UUID(),
        amount: Double,
        type: TransactionType,
        categoryId: String,
        note: String = "",
        date: Date = Date()
    ) {
        self.id = id
        self.amount = amount
        self.type = type
        self.categoryId = categoryId
        self.note = note
        self.date = date
    }
}

struct BackupPayload: Codable {
    var version: Int
    var exportedAt: Date
    var monthlyBudget: Double
    var categories: [Category]
    var transactions: [Transaction]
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

    static func currency(_ value: Double) -> String {
        let formatted = amountFormatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))
        return value < 0 ? "-¥\(formatted)" : "¥\(formatted)"
    }

    static func signedCurrency(_ value: Double, type: TransactionType) -> String {
        let formatted = amountFormatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))
        return "\(type.sign)¥\(formatted)"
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
