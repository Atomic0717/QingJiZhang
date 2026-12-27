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

    @Parameter(title: "分类名称", description: "例如：餐饮、交通、购物、工资", default: "餐饮")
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

struct RecognizeScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "截图识别记账"
    static var description = IntentDescription("离线识别支付成功页面截图中的金额、商户和分类，并打开轻记账确认页供核对修改后保存。")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "支付截图", description: "传入「截屏」得到的支付成功页面图片")
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("从\(\.$screenshot)识别金额并校对记账")
    }

    func perform() async throws -> some IntentResult {
        let imageData = screenshot.data
        let categories = LedgerPersistence.loadPayload().categories
        let draft = await PaymentScreenshotParser.parse(imageData: imageData, categories: categories)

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
