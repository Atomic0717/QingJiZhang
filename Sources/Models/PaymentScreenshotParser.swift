import Foundation
import SwiftUI
import UIKit
import Vision

struct TransactionDraft: Identifiable {
    let id = UUID()
    var amount: Double?
    var type: TransactionType
    var categoryId: String
    var accountId: String?
    var note: String
    var rawOCRText: String
    var sourceLabel: String
    var receiptImageData: Data? = nil
}

@MainActor
final class PendingDraftCoordinator: ObservableObject {
    static let shared = PendingDraftCoordinator()
    @Published var pendingDraft: TransactionDraft?

    private init() {}
}

enum PaymentScreenshotParser {
    private struct OCRLine {
        let text: String
        let height: CGFloat
        let midY: CGFloat
    }

    // Direct text parser for Apple Shortcuts "Extract Text from Image -> 文字识别记账"
    static func parse(
        text: String,
        categories: [Category],
        accounts: [AssetAccount]
    ) -> TransactionDraft {
        let rawLines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let ocrLines = rawLines.enumerated().map { idx, line in
            OCRLine(text: line, height: 0.04, midY: CGFloat(max(0, rawLines.count - idx)) / CGFloat(max(rawLines.count, 1)))
        }
        return parseLines(ocrLines, categories: categories, accounts: accounts, sourcePrefix: "已从提取文字识别")
    }

    // Image OCR parser for in-app PhotosPicker
    static func parse(
        imageData: Data,
        categories: [Category],
        accounts: [AssetAccount]
    ) async -> TransactionDraft {
        let lines = await recognizeLines(from: imageData)
        var draft = parseLines(lines, categories: categories, accounts: accounts, sourcePrefix: "已从截图识别")
        draft.receiptImageData = imageData
        return draft
    }

    private static func parseLines(
        _ lines: [OCRLine],
        categories: [Category],
        accounts: [AssetAccount],
        sourcePrefix: String
    ) -> TransactionDraft {
        let rawText = lines.map { $0.text }.joined(separator: "\n")

        if lines.isEmpty {
            return TransactionDraft(
                amount: nil,
                type: .expense,
                categoryId: "exp_other",
                accountId: nil,
                note: "",
                rawOCRText: "",
                sourceLabel: "未识别到有效文字，请手动输入"
            )
        }

        let detectedAmount = extractBestAmount(from: lines)
        let detectedType = detectType(from: rawText, amountLineText: detectedAmount?.lineText)
        let detectedMerchant = extractMerchant(from: lines, amountLineIndex: detectedAmount?.lineIndex)
        let matchedCategoryId = matchCategory(
            merchant: detectedMerchant,
            fullText: rawText,
            type: detectedType,
            categories: categories
        )
        let matchedAccountId = matchAccount(fullText: rawText, accounts: accounts)

        let summary: String
        if let amt = detectedAmount?.value {
            summary = "\(sourcePrefix) \(Formatters.currency(amt))，请核对后保存"
        } else {
            summary = "未定位到金额，已提取商户信息供核对"
        }

        return TransactionDraft(
            amount: detectedAmount?.value,
            type: detectedType,
            categoryId: matchedCategoryId,
            accountId: matchedAccountId,
            note: detectedMerchant,
            rawOCRText: rawText,
            sourceLabel: summary
        )
    }

    // MARK: - Vision OCR

    private static func recognizeLines(from imageData: Data) async -> [OCRLine] {
        guard let uiImage = UIImage(data: imageData),
              let cgImage = uiImage.cgImage else {
            return []
        }

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["zh-Hans", "en-US"]
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                    let observations = request.results ?? []
                    let sorted = observations.sorted { lhs, rhs in
                        if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > 0.015 {
                            return lhs.boundingBox.midY > rhs.boundingBox.midY
                        }
                        return lhs.boundingBox.minX < rhs.boundingBox.minX
                    }
                    let lines: [OCRLine] = sorted.compactMap { obs in
                        guard let candidate = obs.topCandidates(1).first else { return nil }
                        let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return nil }
                        return OCRLine(
                            text: trimmed,
                            height: obs.boundingBox.height,
                            midY: obs.boundingBox.midY
                        )
                    }
                    continuation.resume(returning: lines)
                } catch {
                    continuation.resume(returning: [])
                }
            }
        }
    }

    // MARK: - Amount Extraction

    private static func extractBestAmount(from lines: [OCRLine]) -> (value: Double, lineIndex: Int, lineText: String)? {
        let maxHeight = max(lines.map { $0.height }.max() ?? 0.01, 0.01)

        let ignoredLineKeywords = [
            "单号", "订单号", "编号", "余额", "剩余", "可用", "优惠", "立减",
            "减免", "满减", "抵扣", "折扣", "原价", "积分", "尾号", "卡号",
            "电话", "热线", "客服", "红包抵", "金币", "预计", "返现", "省"
        ]
        let positiveLineKeywords = [
            "实付", "付款金额", "支付金额", "应付", "合计", "总计", "金额", "消费", "支付成功", "付款成功"
        ]

        let pattern = #"(?:[¥￥]|RMB|CNY)?\s*([+-]?\s*\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        var best: (score: Double, value: Double, lineIndex: Int, lineText: String)?

        for (idx, line) in lines.enumerated() {
            let text = line.text

            if text.contains(":") && !text.contains("¥") && !text.contains("￥") && !text.contains("金额") && !text.contains("实付") {
                continue
            }
            if text.contains("年") && text.contains("月") && text.contains("日") {
                continue
            }
            if ignoredLineKeywords.contains(where: { text.contains($0) }) {
                continue
            }

            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))

            for match in matches {
                let fullMatch = nsText.substring(with: match.range)
                let numRange = match.range(at: 1)
                guard numRange.location != NSNotFound else { continue }
                let rawNum = nsText.substring(with: numRange)
                    .replacingOccurrences(of: ",", with: "")
                    .replacingOccurrences(of: " ", with: "")
                    .replacingOccurrences(of: "+", with: "")
                    .replacingOccurrences(of: "-", with: "")

                guard let value = Double(rawNum), value >= 0.01, value <= 999_999.99 else { continue }

                let hasCurrencySymbol = fullMatch.contains("¥") || fullMatch.contains("￥") || fullMatch.uppercased().contains("RMB") || text.contains("元")
                let hasDecimal = rawNum.contains(".")
                if !hasCurrencySymbol && !hasDecimal { continue }
                if text.contains("%") && !hasCurrencySymbol { continue }
                if rawNum.count > 10 { continue }

                var score: Double = 0
                score += Double(line.height / maxHeight) * 65.0

                if hasCurrencySymbol { score += 45.0 }
                if hasDecimal {
                    let parts = rawNum.split(separator: ".")
                    score += (parts.count == 2 && parts[1].count == 2) ? 22.0 : 10.0
                }
                if positiveLineKeywords.contains(where: { text.contains($0) }) {
                    score += 32.0
                }

                let stripped = text
                    .replacingOccurrences(of: "¥", with: "")
                    .replacingOccurrences(of: "￥", with: "")
                    .replacingOccurrences(of: "元", with: "")
                    .replacingOccurrences(of: "-", with: "")
                    .replacingOccurrences(of: "+", with: "")
                    .replacingOccurrences(of: ",", with: "")
                    .replacingOccurrences(of: " ", with: "")
                if Double(stripped) != nil {
                    score += 30.0
                }

                let prevText = idx > 0 ? lines[idx - 1].text : ""
                let nextText = idx + 1 < lines.count ? lines[idx + 1].text : ""
                if prevText.contains("支付成功") || prevText.contains("付款成功") || nextText.contains("支付成功") {
                    score += 18.0
                }

                // Earlier lines in payment screens are usually the main paid amount
                if idx <= 6 {
                    score += Double(7 - idx) * 2.0
                }

                if best == nil || score > best!.score {
                    best = (score, (value * 100).rounded() / 100, idx, text)
                }
            }
        }

        guard let winner = best else { return nil }
        return (winner.value, winner.lineIndex, winner.lineText)
    }

    // MARK: - Expense vs Income Detection

    private static func detectType(from fullText: String, amountLineText: String?) -> TransactionType {
        let incomeKeywords = ["收款成功", "已存入零钱", "已存入余额", "收到转账", "收款金额", "退款成功", "已退款", "工资到账", "收益到账"]
        let expenseKeywords = ["支付成功", "付款成功", "实付", "消费", "已支付"]

        let hasIncomeWord = incomeKeywords.contains(where: { fullText.contains($0) })
        let hasExpenseWord = expenseKeywords.contains(where: { fullText.contains($0) })

        if hasIncomeWord && !hasExpenseWord {
            return .income
        }
        if let line = amountLineText?.trimmingCharacters(in: .whitespaces), line.hasPrefix("+") {
            return .income
        }
        return .expense
    }

    // MARK: - Merchant / Note Extraction

    private static func extractMerchant(from lines: [OCRLine], amountLineIndex: Int?) -> String {
        let labelPrefixes = ["收款方", "商户全称", "商户名称", "商户", "商家", "付款给", "交易对象", "商品说明", "商品"]

        for (idx, line) in lines.enumerated() {
            let text = line.text
            for prefix in labelPrefixes {
                if text.hasPrefix(prefix) {
                    var remainder = String(text.dropFirst(prefix.count))
                        .trimmingCharacters(in: CharacterSet(charactersIn: " :：·-"))
                    if remainder.isEmpty, idx + 1 < lines.count {
                        remainder = lines[idx + 1].text.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    let cleaned = cleanMerchantName(remainder)
                    if !cleaned.isEmpty {
                        return cleaned
                    }
                }
            }
        }

        let boilerplateExact: Set<String> = [
            "支付成功", "付款成功", "收款成功", "完成", "确定", "返回", "返回商家",
            "查看账单", "账单详情", "微信支付", "支付宝", "云闪付", "Apple Pay",
            "零钱", "零钱通", "余额", "余额宝", "花呗", "信用卡", "支付方式",
            "当前状态", "支付时间", "交易单号", "商户单号", "安全保障", "摇一摇",
            "去看看", "立即领取", "免费领", "立减金", "支付有礼", "服务", "订单详情"
        ]
        let boilerplateContains = [
            "支付成功", "付款成功", "已优惠", "立减", "银行", "零钱", "余额宝",
            "花呗", "信用卡", "单号", "支付时间", "支付方式", "查看", "完成",
            "微信支付", "支付宝", "积分", "优惠券", "摇一摇", "有礼", "客服", "保障"
        ]

        func isValidMerchantCandidate(_ text: String) -> Bool {
            let cleaned = cleanMerchantName(text)
            guard cleaned.count >= 2, cleaned.count <= 24 else { return false }
            if boilerplateExact.contains(cleaned) { return false }
            if boilerplateContains.contains(where: { cleaned.contains($0) }) { return false }
            if cleaned.contains("¥") || cleaned.contains("￥") || cleaned.contains(":") || cleaned.contains("5G") || cleaned.contains("%") {
                return false
            }
            let digitCount = cleaned.filter { $0.isNumber }.count
            if digitCount > cleaned.count / 2 { return false }
            return true
        }

        if let amtIdx = amountLineIndex {
            let nearbyIndices = [amtIdx - 1, amtIdx - 2, amtIdx + 1, amtIdx + 2]
            for i in nearbyIndices where i >= 0 && i < lines.count {
                if isValidMerchantCandidate(lines[i].text) {
                    return cleanMerchantName(lines[i].text)
                }
            }
        }

        for line in lines where isValidMerchantCandidate(line.text) {
            return cleanMerchantName(line.text)
        }

        return ""
    }

    private static func cleanMerchantName(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count > 22 {
            s = String(s.prefix(22))
        }
        return s
    }

    // MARK: - Smart Account Matching

    static func matchAccount(fullText: String, accounts: [AssetAccount]) -> String? {
        guard !accounts.isEmpty else { return nil }
        let lower = fullText.lowercased()

        // 1. Exact account name match first (handles custom banks like "招商银行", "花呗", "余额宝")
        for acc in accounts {
            let name = acc.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if name.count >= 2 && lower.contains(name) {
                return acc.id
            }
        }

        // 2. Common Chinese payment keyword matching
        if lower.contains("微信") || lower.contains("零钱") {
            if let acc = accounts.first(where: { $0.name.contains("微信") }) { return acc.id }
        }
        if lower.contains("支付宝") || lower.contains("余额宝") || lower.contains("花呗") {
            if let acc = accounts.first(where: { $0.name.contains("支付宝") }) { return acc.id }
        }
        if lower.contains("银行") || lower.contains("储蓄卡") || lower.contains("借记卡") || lower.contains("云闪付") {
            if let acc = accounts.first(where: { $0.kind == .bank || $0.name.contains("银行") }) { return acc.id }
        }
        return nil
    }

    // MARK: - Smart Category Matching

    static func matchCategory(
        merchant: String,
        fullText: String,
        type: TransactionType,
        categories: [Category]
    ) -> String {
        let combined = "\(merchant) \(fullText)".lowercased()
        let typedCategories = categories.filter { $0.type == type }

        for cat in typedCategories where cat.isCustom {
            if !cat.name.isEmpty && combined.contains(cat.name.lowercased()) {
                return cat.id
            }
        }

        if type == .expense {
            let rules: [(id: String, keywords: [String])] = [
                ("exp_food", [
                    "餐", "饭", "面", "粉", "粥", "火锅", "烧烤", "烤肉", "奶茶", "咖啡",
                    "瑞幸", "星巴克", "luckin", "starbucks", "麦当劳", "肯德基", "kfc",
                    "必胜客", "汉堡", "霸王茶姬", "喜茶", "奈雪", "蜜雪", "茶百道", "古茗",
                    "美团外卖", "饿了么", "食堂", "小吃", "烘焙", "蛋糕", "面包", "水果",
                    "海底捞", "茶", "酒", "料理", "寿司", "披萨", "炸鸡", "零食", "甜品", "早点", "早餐", "午餐", "晚餐"
                ]),
                ("exp_transport", [
                    "地铁", "公交", "滴滴", "打车", "出行", "高德", "哈啰", "青桔", "单车",
                    "12306", "铁路", "高铁", "火车", "航空", "机票", "加油", "中石化", "中石油",
                    "充电", "停车", "高速", "etc", "网约车", "出租车", "顺风车"
                ]),
                ("exp_shopping", [
                    "淘宝", "天猫", "京东", "拼多多", "抖音", "唯品会", "得物", "山姆",
                    "盒马", "沃尔玛", "永辉", "大润发", "超市", "便利店", "7-11", "全家",
                    "罗森", "名创优品", "百货", "商城", "apple", "数码", "百亿补贴"
                ]),
                ("exp_daily", [
                    "屈臣氏", "日用", "纸巾", "洗衣", "清洁", "五金", "快递", "顺丰",
                    "菜鸟", "驿站", "理发", "美发", "洗护", "生活用品"
                ]),
                ("exp_home", [
                    "水费", "电费", "燃气", "煤气", "物业", "房租", "租金", "宽带",
                    "宜家", "家居", "家电", "供暖", "国网", "南方电网"
                ]),
                ("exp_fun", [
                    "电影", "影城", "猫眼", "淘票票", "ktv", "游戏", "steam", "腾讯视频",
                    "爱奇艺", "优酷", "b站", "哔哩哔哩", "qq音乐", "网易云", "会员",
                    "门票", "景点", "乐园", "网吧", "剧本杀", "台球"
                ]),
                ("exp_health", [
                    "医院", "药房", "药店", "大药房", "诊所", "体检", "口腔", "牙科",
                    "医保", "挂号", "医疗", "门诊", "保健"
                ]),
                ("exp_study", [
                    "书店", "图书", "课程", "培训", "考试", "教育", "文具", "知乎",
                    "得到", "考研", "英语", "学习"
                ]),
                ("exp_clothes", [
                    "优衣库", "uniqlo", "zara", "耐克", "nike", "阿迪", "adidas",
                    "服饰", "服装", "男装", "女装", "鞋", "衣", "羽绒"
                ]),
                ("exp_telecom", [
                    "中国移动", "中国联通", "中国电信", "话费", "流量", "手机充值", "通讯"
                ]),
                ("exp_social", [
                    "红包", "礼金", "送礼", "鲜花", "花店", "人情", "请客"
                ])
            ]

            for rule in rules {
                if rule.keywords.contains(where: { combined.contains($0) }),
                   typedCategories.contains(where: { $0.id == rule.id }) {
                    return rule.id
                }
            }
            return typedCategories.first(where: { $0.id == "exp_other" })?.id ?? (typedCategories.first?.id ?? "exp_other")
        } else {
            let rules: [(id: String, keywords: [String])] = [
                ("inc_allowance", ["生活费", "零花钱", "家用"]),
                ("inc_salary", ["工资", "薪资", "发薪", "代发"]),
                ("inc_bonus", ["奖金", "绩效", "年终"]),
                ("inc_invest", ["理财", "基金", "分红", "收益", "利息", "股息"]),
                ("inc_reimburse", ["报销", "退款", "退货"]),
                ("inc_gift", ["红包", "礼金", "转账"])
            ]
            for rule in rules {
                if rule.keywords.contains(where: { combined.contains($0) }),
                   typedCategories.contains(where: { $0.id == rule.id }) {
                    return rule.id
                }
            }
            return typedCategories.first(where: { $0.id == "inc_other" })?.id ?? (typedCategories.first?.id ?? "inc_other")
        }
    }
}
