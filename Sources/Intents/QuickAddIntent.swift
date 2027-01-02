import AppIntents
import Foundation

enum IntentTransactionType: String, AppEnum {
    case expense
    case income

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "收支类型"

    static var caseDisplayRepresentations: [IntentTransactionType: DisplayRepresentation] = [
        .expense: "支出",
        .income: "收入"
    ]

    var modelType: TransactionType {
        switch self {
        case .expense: return .expense
        case .income: return .income
        }
    }
}

struct QuickAddTransactionIntent: AppIntent {
    static var title: LocalizedStringResource = "快捷记一笔"
    static var description = IntentDescription("无需打开轻记账即可后台快速记录一笔支出或收入。")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "金额", description: "本次支出或收入的金额")
    var amount: Double

    @Parameter(title: "类型", default: .expense)
    var type: IntentTransactionType

    @Parameter(title: "分类名称", description: "例如：餐饮、交通、购物、工资、生活费", default: "餐饮")
    var categoryName: String

    @Parameter(title: "备注", description: "选填备注信息")
    var note: String?

    static var parameterSummary: some ParameterSummary {
        Summary("记录一笔\(\.$type) ¥\(\.$amount)") {
            \.$categoryName
            \.$note
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount > 0 else {
            return .result(dialog: "金额必须大于 0。")
        }

        let saved = LedgerPersistence.appendFromShortcut(
            amount: amount,
            type: type.modelType,
            categoryName: categoryName,
            note: note
        )
        let formatted = Formatters.currency(saved.transaction.amount)
        let typeText = type == .expense ? "支出" : "收入"
        return .result(dialog: "已记录\(typeText) \(formatted)（\(saved.categoryDisplayName)）")
    }
}

struct RecognizeScreenContentIntent: AppIntent {
    static var title: LocalizedStringResource = "屏幕内容记账"
    static var description = IntentDescription("接收快捷指令「获取屏幕上的内容（文字）」输出的全部可见文本，免截图零 OCR 误差，精准提取实付金额、分类与付款账户并弹出轻记账校对。")
    static var openAppWhenRun: Bool = true

    @Parameter(
        title: "屏幕文字列表",
        description: "自动接收上一步「获取屏幕上的文字（全部可见）」输出的文本列表",
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var screenTexts: [String]

    static var parameterSummary: some ParameterSummary {
        Summary("从\(\.$screenTexts)提取账单并校对")
    }

    func perform() async throws -> some IntentResult {
        let payload = LedgerPersistence.loadPayload()
        let draft = PaymentScreenshotParser.parseScreenTexts(
            screenTexts,
            categories: payload.categories,
            accounts: payload.accounts
        )

        await MainActor.run {
            PendingDraftCoordinator.shared.pendingDraft = draft
        }
        return .result()
    }
}

struct RecognizeTextIntent: AppIntent {
    static var title: LocalizedStringResource = "文字识别记账"
    static var description = IntentDescription("接收快捷指令「从图像提取文本」得到的文字，自动提取实付金额、分类与付款账户，并提供干净商户候选供点选填入备注。")
    static var openAppWhenRun: Bool = true

    @Parameter(
        title: "识别文字",
        description: "自动接收上一步「从图像提取文本」得到的文字",
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var recognizedText: String

    static var parameterSummary: some ParameterSummary {
        Summary("从\(\.$recognizedText)提取账单并校对")
    }

    func perform() async throws -> some IntentResult {
        let payload = LedgerPersistence.loadPayload()
        let draft = PaymentScreenshotParser.parse(
            text: recognizedText,
            categories: payload.categories,
            accounts: payload.accounts
        )

        await MainActor.run {
            PendingDraftCoordinator.shared.pendingDraft = draft
        }
        return .result()
    }
}

struct QingJiZhangShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickAddTransactionIntent(),
            phrases: [
                "用\(.applicationName)记一笔",
                "在\(.applicationName)记录收支"
            ],
            shortTitle: "快捷记一笔",
            systemImageName: "plus.circle.fill"
        )
    }
}
