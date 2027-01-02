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
    var candidateNotes: [String] = []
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

    // 1) 3-step screenshot OCR chain ("截屏 -> 从图像提取文本 -> 文字识别记账")
    static func parse(
        text: String,
        categories: [Category],
        accounts: [AssetAccount],
        sourcePrefix: String = "已从提取文字识别"
    ) -> TransactionDraft {
        let rawLines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let ocrLines = rawLines.enumerated().map { idx, line in
            OCRLine(
                text: line,
                height: 0.04,
                midY: CGFloat(max(0, rawLines.count - idx)) / CGFloat(max(rawLines.count, 1))
            )
        }
        return parseLines(ocrLines, categories: categories, accounts: accounts, sourcePrefix: sourcePrefix)
    }

    // 2) New 2-step direct screen content chain ("获取屏幕上的内容(文字) -> 屏幕内容记账")
    static func parseScreenTexts(
        _ screenTexts: [String],
        categories: [Category],
        accounts: [AssetAccount]
    ) -> TransactionDraft {
        let flattened = screenTexts
            .flatMap { $0.components(separatedBy: .newlines) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let ocrLines = flattened.enumerated().map { idx, line in
            OCRLine(
                text: line,
                height: 0.04,
                midY: CGFloat(max(0, flattened.count - idx)) / CGFloat(max(flattened.count, 1))
            )
        }
        return parseLines(ocrLines, categories: categories, accounts: accounts, sourcePrefix: "已从屏幕内容识别")
    }

    // 3) In-app PhotosPicker Vision OCR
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

    // MARK: - Core Parsing Pipeline

    private static func parseLines(
        _ originalLines: [OCRLine],
        categories: [Category],
        accounts: [AssetAccount],
        sourcePrefix: String
    ) -> TransactionDraft {
        let rawText = originalLines.map { $0.text }.joined(separator: "\n")

        if originalLines.isEmpty {
            return TransactionDraft(
                amount: nil,
                type: .expense,
                categoryId: "exp_other",
                accountId: nil,
                note: "",
                candidateNotes: [],
                rawOCRText: "",
                sourceLabel: "未识别到有效文字，请手动输入"
            )
        }

        // Normalize Traditional -> Simplified Chinese (e.g. 回首頁 -> 回首页, 花唄 -> 花呗, 支付寶 -> 支付宝)
        let normalizedLines = originalLines.map { line in
            OCRLine(
                text: normalizeToSimplified(line.text),
                height: line.height,
                midY: line.midY
            )
        }

        // Cut off bottom marketing / ad noise before parsing amount, category, account, or notes
        let coreLines = trimAdSection(from: normalizedLines)
        let coreText = coreLines.map { $0.text }.joined(separator: "\n")

        let detectedAmount = extractBestAmount(from: coreLines)
        let detectedType = detectType(from: coreText, amountLineText: detectedAmount?.lineText)
        let paymentMethod = extractPaymentMethod(from: coreLines)
        let candidates = extractCandidateNotes(
            from: coreLines,
            amountLineIndex: detectedAmount?.lineIndex,
            paymentMethod: paymentMethod
        )
        let primaryMerchant = candidates.first ?? ""

        let matchedCategoryId = matchCategory(
            merchant: primaryMerchant,
            fullText: coreText,
            type: detectedType,
            categories: categories
        )
        let matchedAccountId = matchAccount(
            paymentMethod: paymentMethod,
            fullText: coreText,
            accounts: accounts
        )

        let matchedCatName = categories.first(where: { $0.id == matchedCategoryId })?.name
        let matchedAccName = accounts.first(where: { $0.id == matchedAccountId })?.name

        let summary: String
        if let amt = detectedAmount?.value {
            var details: [String] = [Formatters.currency(amt)]
            if let catName = matchedCatName { details.append(catName) }
            if let accName = matchedAccName { details.append(accName) }
            summary = "\(sourcePrefix) \(details.joined(separator: " · "))，请核对后保存"
        } else {
            summary = "未定位到实付金额，请核对金额后保存"
        }

        // Per user preference: leave note EMPTY by default; provide clean candidateNotes for 1-tap selection
        return TransactionDraft(
            amount: detectedAmount?.value,
            type: detectedType,
            categoryId: matchedCategoryId,
            accountId: matchedAccountId,
            note: "",
            candidateNotes: candidates,
            rawOCRText: rawText,
            sourceLabel: summary
        )
    }

    private static func normalizeToSimplified(_ text: String) -> String {
        let converted = text.applyingTransform(StringTransform("Traditional-Simplified"), reverse: false) ?? text
        return converted
            .replacingOccurrences(of: "花唄", with: "花呗")
            .replacingOccurrences(of: "餘額", with: "余额")
            .replacingOccurrences(of: "零錢", with: "零钱")
            .replacingOccurrences(of: "銀行", with: "银行")
            .replacingOccurrences(of: "儲蓄卡", with: "储蓄卡")
            .replacingOccurrences(of: "支付寶", with: "支付宝")
    }

    private static func trimAdSection(from lines: [OCRLine]) -> [OCRLine] {
        let adBoundaryKeywords = [
            "恭喜你获得", "恭喜获得", "做任务领", "今日已碰出", "高德扫街榜",
            "推荐这家店", "评价本店", "支付有礼", "摇一摇", "去看看", "去领取",
            "立即领取", "免费领", "下一单立", "购卡得", "猜你喜欢", "精选推荐",
            "专属福利", "团购红包", "领红包", "点击领取", "附近优惠", "买单立减",
            "步行", "距您", "邀你反馈", "红包金额可叠加", "立即抢"
        ]

        var result: [OCRLine] = []
        for (idx, line) in lines.enumerated() {
            let t = line.text
            if idx >= 2 && adBoundaryKeywords.contains(where: { t.contains($0) }) {
                break
            }
            result.append(line)
        }
        return result.isEmpty ? lines : result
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
                request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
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

    // MARK: - Enhanced Amount Extraction (with OCR-Symbol Tolerance & Math Cross-Check)

    private struct AmountCandidate {
        let value: Double
        let lineIndex: Int
        let lineText: String
        var score: Double
    }

    private static func extractBestAmount(from lines: [OCRLine]) -> (value: Double, lineIndex: Int, lineText: String)? {
        let maxHeight = max(lines.map { $0.height }.max() ?? 0.01, 0.01)

        let hardIgnoredKeywords = [
            "单号", "订单号", "编号", "余额", "剩余", "可用", "原价", "积分",
            "尾号", "卡号", "电话", "热线", "客服", "金币", "能量", "葵花籽",
            "米", "分钟", "小时", "公里"
        ]
        let discountKeywords = [
            "优惠", "立减", "减免", "满减", "抵扣", "折扣", "红包抵", "返现", "省", "代金券", "立省", "优惠券"
        ]
        let discountExactPrevLabels: Set<String> = [
            "券", "优惠", "优惠券", "红包", "立减", "满减", "折扣", "抵扣", "代金券", "积分抵扣"
        ]
        let positiveLineKeywords = [
            "实付", "实际支付", "付款金额", "支付金额", "应付", "合计", "总计", "金额", "消费", "支付成功", "付款成功"
        ]
        let successHeaders = ["支付成功", "付款成功", "收款成功", "交易成功", "扣款成功"]

        let successHeaderIndex = lines.firstIndex(where: { line in
            successHeaders.contains(where: { line.text.contains($0) })
        })

        // Match normal currency symbols AND common OCR misreads of ¥ (·, •, *, Y, 羊)
        let pattern = #"(?:[¥￥·•\*]|RMB|CNY)?\s*([+-]?\s*\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        var candidates: [AmountCandidate] = []
        var discountValues: [Double] = []

        for (idx, line) in lines.enumerated() {
            let text = line.text
            let trimmed = text.trimmingCharacters(in: .whitespaces)
            let prevText = idx > 0 ? lines[idx - 1].text.trimmingCharacters(in: .whitespaces) : ""

            if text.contains(":") && !text.contains("¥") && !text.contains("￥") && !text.contains("金额") && !text.contains("实付") {
                continue
            }
            if text.contains("年") && text.contains("月") && text.contains("日") {
                continue
            }
            if hardIgnoredKeywords.contains(where: { text.contains($0) }) {
                continue
            }

            let isMinusCurrency = trimmed.hasPrefix("-¥") || trimmed.hasPrefix("- ¥")
                || trimmed.hasPrefix("-￥") || trimmed.hasPrefix("- ￥")
                || trimmed.hasPrefix("－¥") || trimmed.hasPrefix("－ ¥")
                || trimmed.hasPrefix("-·") || trimmed.hasPrefix("- ·")
            let prevIsDiscountLabel = discountExactPrevLabels.contains(prevText)
                || discountKeywords.contains(where: { prevText.contains($0) })
            let lineIsDiscount = discountKeywords.contains(where: { text.contains($0) }) || prevIsDiscountLabel

            let nsText = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))

            for match in matches {
                let fullMatch = nsText.substring(with: match.range)
                let numRange = match.range(at: 1)
                guard numRange.location != NSNotFound else { continue }
                let rawSigned = nsText.substring(with: numRange).replacingOccurrences(of: " ", with: "")
                let rawNum = rawSigned
                    .replacingOccurrences(of: ",", with: "")
                    .replacingOccurrences(of: "+", with: "")
                    .replacingOccurrences(of: "-", with: "")

                guard let value = Double(rawNum), value >= 0.01, value <= 999_999.99 else { continue }
                if rawNum.count > 10 { continue }

                let roundedVal = (value * 100).rounded() / 100

                // Record discount values for mathematical cross-check (Original - Discount = Paid!)
                if lineIsDiscount || (isMinusCurrency && (successHeaderIndex == nil || idx > (successHeaderIndex! + 2))) {
                    discountValues.append(roundedVal)
                    continue
                }

                let hasTrueCurrency = fullMatch.contains("¥") || fullMatch.contains("￥")
                    || fullMatch.uppercased().contains("RMB") || fullMatch.uppercased().contains("CNY")
                    || text.contains("元")
                let hasCorruptedCurrency = fullMatch.contains("·") || fullMatch.contains("•") || fullMatch.contains("*")
                let hasDecimal = rawNum.contains(".")
                let hasTwoDecimals = hasDecimal && (rawNum.split(separator: ".").last?.count == 2)

                if !hasTrueCurrency && !hasDecimal { continue }
                if text.contains("%") && !hasTrueCurrency { continue }

                let stripped = text
                    .replacingOccurrences(of: "¥", with: "")
                    .replacingOccurrences(of: "￥", with: "")
                    .replacingOccurrences(of: "·", with: "")
                    .replacingOccurrences(of: "•", with: "")
                    .replacingOccurrences(of: "*", with: "")
                    .replacingOccurrences(of: "元", with: "")
                    .replacingOccurrences(of: "-", with: "")
                    .replacingOccurrences(of: "+", with: "")
                    .replacingOccurrences(of: ",", with: "")
                    .replacingOccurrences(of: " ", with: "")
                let isStandaloneAmount = Double(stripped) != nil

                var score: Double = 0
                score += Double(line.height / maxHeight) * 60.0

                if hasTrueCurrency {
                    score += 40.0
                } else if hasCorruptedCurrency && hasDecimal {
                    // iOS OCR frequently misreads bold ¥ as · or • on Alipay/WeChat screens
                    score += 36.0
                }

                if hasTwoDecimals {
                    score += 24.0
                } else if hasDecimal {
                    score += 10.0
                }

                if isStandaloneAmount {
                    score += 34.0
                }

                if positiveLineKeywords.contains(where: { text.contains($0) }) {
                    score += 34.0
                }

                // Hero paid amount right below "支付成功 / 付款成功" (within 1-3 lines)
                if let headerIdx = successHeaderIndex, idx > headerIdx && idx <= headerIdx + 3 {
                    if isStandaloneAmount && (hasDecimal || hasTrueCurrency) {
                        score += 95.0
                    } else {
                        score += 45.0
                    }
                } else if idx <= 3 && isStandaloneAmount && hasTwoDecimals {
                    score += 35.0
                }

                // Earlier lines in payment screens are strongly favored over detail breakdown rows
                if idx <= 6 {
                    score += Double(7 - idx) * 3.0
                }

                candidates.append(AmountCandidate(value: roundedVal, lineIndex: idx, lineText: text, score: score))
            }
        }

        // Mathematical cross-check: if OriginalPrice - Discount == PaidAmount, lock PaidAmount!
        if !discountValues.isEmpty && candidates.count >= 2 {
            for d in discountValues {
                for i in candidates.indices {
                    for j in candidates.indices where i != j {
                        let high = candidates[i].value
                        let low = candidates[j].value
                        if high > low && abs((high - d) - low) < 0.015 {
                            candidates[j].score += 130.0
                            candidates[i].score -= 65.0
                        }
                    }
                }
            }
        }

        guard let winner = candidates.max(by: { $0.score < $1.score }) else { return nil }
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

    // MARK: - Payment Method Extraction & Smart Account Matching

    private static func extractPaymentMethod(from lines: [OCRLine]) -> String? {
        let methodLabels = ["交易方式", "支付方式", "付款方式", "扣款方式", "收款方式"]
        for (idx, line) in lines.enumerated() {
            let text = line.text
            for label in methodLabels {
                if text.hasPrefix(label) {
                    let rem = String(text.dropFirst(label.count))
                        .trimmingCharacters(in: CharacterSet(charactersIn: " :：·-"))
                    if !rem.isEmpty {
                        return rem
                    }
                    if idx + 1 < lines.count {
                        let next = lines[idx + 1].text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !next.isEmpty && next.count <= 24 {
                            return next
                        }
                    }
                }
            }
        }
        return nil
    }

    static func matchAccount(
        paymentMethod: String? = nil,
        fullText: String,
        accounts: [AssetAccount]
    ) -> String? {
        guard !accounts.isEmpty else { return nil }

        func matchAgainstText(_ source: String) -> String? {
            let lower = normalizeToSimplified(source).lowercased()

            // 1. Exact/substring match against user's own accounts (prefer longer specific name first, e.g. "招商银行" before "银行")
            let sortedAccounts = accounts.sorted { $0.name.count > $1.name.count }
            for acc in sortedAccounts {
                let name = normalizeToSimplified(acc.name).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if name.count >= 2 && lower.contains(name) {
                    return acc.id
                }
            }

            // 2. Credit / Huabei / Baitiao matching
            if lower.contains("花呗") || lower.contains("白条") || lower.contains("信用卡") {
                if lower.contains("花呗"),
                   let acc = accounts.first(where: { $0.name.contains("花呗") }) {
                    return acc.id
                }
                if lower.contains("白条"),
                   let acc = accounts.first(where: { $0.name.contains("白条") }) {
                    return acc.id
                }
                if lower.contains("信用卡"),
                   let acc = accounts.first(where: { $0.kind == .credit || $0.name.contains("信用") }) {
                    return acc.id
                }
                if lower.contains("花呗"),
                   let acc = accounts.first(where: { $0.name.contains("支付宝") }) {
                    return acc.id
                }
            }

            // 3. Common wallet & bank keywords
            if lower.contains("微信") || lower.contains("零钱") {
                if let acc = accounts.first(where: { $0.name.contains("微信") }) { return acc.id }
            }
            if lower.contains("支付宝") || lower.contains("余额宝") || lower.contains("账户余额") || lower.contains("森林能量") || lower.contains("回首页") {
                if let acc = accounts.first(where: { $0.name.contains("支付宝") }) { return acc.id }
            }
            if lower.contains("银行") || lower.contains("储蓄卡") || lower.contains("借记卡") || lower.contains("云闪付") {
                if let acc = accounts.first(where: { $0.kind == .bank || $0.name.contains("银行") }) { return acc.id }
            }
            return nil
        }

        // Priority 1: Match explicit payment method line first (e.g. "花呗", "招商银行(1234)", "零钱")
        if let method = paymentMethod, let matched = matchAgainstText(method) {
            return matched
        }

        // Priority 2: Match pre-ad core receipt text
        return matchAgainstText(fullText)
    }

    // MARK: - Clean Candidate Notes (for 1-Tap User Picker, Never Auto-Filled)

    private static func extractCandidateNotes(
        from lines: [OCRLine],
        amountLineIndex: Int?,
        paymentMethod: String?
    ) -> [String] {
        var results: [String] = []
        var seen: Set<String> = []

        func appendCandidate(_ raw: String) {
            let cleaned = cleanMerchantName(raw)
            guard cleaned.count >= 2, cleaned.count <= 22 else { return }
            guard !seen.contains(cleaned) else { return }
            seen.insert(cleaned)
            results.append(cleaned)
        }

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
                    if isCleanNoteCandidate(remainder) {
                        appendCandidate(remainder)
                    }
                }
            }
        }

        // Scan nearby lines around the amount first, then the rest of the core receipt
        var orderedIndices: [Int] = []
        if let amtIdx = amountLineIndex {
            for offset in [1, 2, 3, -1, -2, 4, 5] {
                let target = amtIdx + offset
                if target >= 0 && target < lines.count && !orderedIndices.contains(target) {
                    orderedIndices.append(target)
                }
            }
        }
        for idx in lines.indices where !orderedIndices.contains(idx) {
            orderedIndices.append(idx)
        }

        for idx in orderedIndices {
            let text = lines[idx].text
            if isCleanNoteCandidate(text) {
                appendCandidate(text)
            }
            if results.count >= 5 { break }
        }

        if let method = paymentMethod, results.count < 6 {
            appendCandidate(method)
        }

        return Array(results.prefix(6))
    }

    private static func isCleanNoteCandidate(_ raw: String) -> Bool {
        let cleaned = cleanMerchantName(raw)
        guard cleaned.count >= 2, cleaned.count <= 22 else { return false }

        let exactIgnore: Set<String> = [
            "支付成功", "付款成功", "收款成功", "交易成功", "完成", "确定", "返回",
            "回首页", "返回商家", "查看账单", "账单详情", "微信支付", "支付宝", "云闪付",
            "Apple Pay", "零钱", "零钱通", "余额", "余额宝", "花呗", "信用卡",
            "支付方式", "交易方式", "付款方式", "当前状态", "支付时间", "交易单号",
            "商户单号", "安全保障", "摇一摇", "去看看", "去领取", "立即领取", "免费领",
            "立减金", "支付有礼", "服务", "订单详情", "券", "优惠", "红包", "备注"
        ]
        let containsIgnore = [
            "支付成功", "付款成功", "收款成功", "已优惠", "立减", "单号", "支付时间",
            "支付方式", "交易方式", "付款方式", "查看", "完成", "积分", "优惠券",
            "摇一摇", "有礼", "客服", "保障", "森林能量", "葵花籽", "恭喜", "做任务",
            "红包", "高德扫街", "推荐这家店", "评价本店", "回首页", "步行", "去领取", "去看看"
        ]

        if exactIgnore.contains(cleaned) { return false }
        if containsIgnore.contains(where: { cleaned.contains($0) }) { return false }
        if cleaned.contains("¥") || cleaned.contains("￥") || cleaned.contains(":") || cleaned.contains("：")
            || cleaned.contains("5G") || cleaned.contains("%") {
            return false
        }

        // Reject pure or mostly numeric strings (like "· 8.00", "13:40", "2026-12-31")
        let strippedNum = cleaned
            .replacingOccurrences(of: "·", with: "")
            .replacingOccurrences(of: "•", with: "")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "+", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "")
        if Double(strippedNum) != nil { return false }

        let digitCount = cleaned.filter { $0.isNumber }.count
        if digitCount > cleaned.count / 2 { return false }
        return true
    }

    private static func cleanMerchantName(_ raw: String) -> String {
        var s = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "·•*()-—_[]【】"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count > 22 {
            s = String(s.prefix(22))
        }
        return s
    }

    // MARK: - Smart Category Matching

    static func matchCategory(
        merchant: String,
        fullText: String,
        type: TransactionType,
        categories: [Category]
    ) -> String {
        let combined = normalizeToSimplified("\(merchant) \(fullText)").lowercased()
        let typedCategories = categories.filter { $0.type == type }

        for cat in typedCategories where cat.isCustom {
            if !cat.name.isEmpty && combined.contains(cat.name.lowercased()) {
                return cat.id
            }
        }

        if type == .expense {
            let rules: [(id: String, keywords: [String])] = [
                ("exp_food", [
                    "餐", "饭", "面", "粉", "炒粉", "粥", "火锅", "烧烤", "烤肉", "奶茶", "咖啡",
                    "瑞幸", "星巴克", "luckin", "starbucks", "麦当劳", "肯德基", "kfc",
                    "必胜客", "汉堡", "霸王茶姬", "喜茶", "奈雪", "蜜雪", "茶百道", "古茗",
                    "美团外卖", "饿了么", "食堂", "小吃", "烘焙", "蛋糕", "面包", "水果",
                    "海底捞", "茶", "酒", "料理", "寿司", "披萨", "炸鸡", "零食", "甜品", "早点", "早餐", "午餐", "晚餐"
                ]),
                ("exp_transport", [
                    "地铁", "公交", "滴滴", "打车", "出行", "高德打车", "哈啰", "青桔", "单车",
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
