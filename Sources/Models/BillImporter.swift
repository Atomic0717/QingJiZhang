import Foundation

enum BillImportSource: String {
    case wechat = "微信支付账单"
    case alipay = "支付宝账单"
    case generic = "外部账单"
}

struct BillImportPreview: Identifiable {
    let id = UUID()
    let source: BillImportSource
    let filename: String
    let newTransactions: [Transaction]
    let duplicateCount: Int
    let skippedCount: Int

    var totalExpense: Double {
        newTransactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
    }

    var totalIncome: Double {
        newTransactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
    }
}

enum BillImportError: LocalizedError {
    case unreadableFile
    case unsupportedFormat
    case noHeaderFound
    case noValidRows

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "无法读取该文件，请确认文件完整且未加密。"
        case .unsupportedFormat:
            return "仅支持微信/支付宝导出的 .csv 或 .xlsx 账单文件。"
        case .noHeaderFound:
            return "未识别到微信或支付宝账单表头（需包含「交易时间」「收/支」「金额」列）。"
        case .noValidRows:
            return "账单中未找到可导入的有效收支记录。"
        }
    }
}

enum BillImporter {
    static func parse(
        data: Data,
        filename: String,
        categories: [Category],
        accounts: [AssetAccount],
        existingTransactions: [Transaction]
    ) throws -> BillImportPreview {
        let lower = filename.lowercased()
        let isZipSignature = data.count >= 4
            && data[data.startIndex] == 0x50
            && data[data.startIndex + 1] == 0x4B

        let rows: [[String]]
        if lower.hasSuffix(".xlsx") || isZipSignature {
            rows = try parseXLSX(data: data)
        } else if lower.hasSuffix(".csv") || lower.hasSuffix(".txt") {
            let text = decodeText(from: data)
            rows = parseCSV(text)
        } else {
            // Try CSV decoding as fallback
            let text = decodeText(from: data)
            guard !text.isEmpty else { throw BillImportError.unsupportedFormat }
            rows = parseCSV(text)
        }

        return try buildPreview(
            rows: rows,
            filename: filename,
            categories: categories,
            accounts: accounts,
            existingTransactions: existingTransactions
        )
    }

    // MARK: - Text Encoding (UTF-8 + GB18030 for Alipay CSV)

    private static func decodeText(from data: Data) -> String {
        // Strip UTF-8 BOM if present
        var clean = data
        if clean.count >= 3,
           clean[clean.startIndex] == 0xEF,
           clean[clean.startIndex + 1] == 0xBB,
           clean[clean.startIndex + 2] == 0xBF {
            clean = clean.dropFirst(3)
        }
        if let utf8 = String(data: clean, encoding: .utf8) {
            return utf8
        }
        let gbEncoding = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
        if let gb = String(data: clean, encoding: String.Encoding(rawValue: gbEncoding)) {
            return gb
        }
        return String(decoding: clean, as: UTF8.self)
    }

    // MARK: - RFC-4180 CSV Parser

    private static func parseCSV(_ content: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(content)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                if ch == "\"" {
                    inQuotes = true
                } else if ch == "," {
                    row.append(field)
                    field = ""
                } else if ch == "\r" {
                    if i + 1 < chars.count && chars[i + 1] == "\n" {
                        i += 1
                    }
                    row.append(field)
                    rows.append(row)
                    row = []
                    field = ""
                } else if ch == "\n" {
                    row.append(field)
                    rows.append(row)
                    row = []
                    field = ""
                } else {
                    field.append(ch)
                }
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }

    // MARK: - Zero-Dependency XLSX Parser (ZIP Central Directory + Raw Deflate + XMLParser)

    private static func parseXLSX(data: Data) throws -> [[String]] {
        let entries = extractZipEntries(from: data)
        guard !entries.isEmpty else { throw BillImportError.unreadableFile }

        let sharedStrings: [String]
        if let ssData = entries["xl/sharedstrings.xml"] {
            sharedStrings = SharedStringsXMLParser.parse(ssData)
        } else {
            sharedStrings = []
        }

        let sheetData = entries["xl/worksheets/sheet1.xml"]
            ?? entries.first(where: { $0.key.hasPrefix("xl/worksheets/sheet") && $0.key.hasSuffix(".xml") })?.value

        guard let sheetData else { throw BillImportError.unreadableFile }
        return WorksheetXMLParser.parse(sheetData, sharedStrings: sharedStrings)
    }

    private static func extractZipEntries(from data: Data) -> [String: Data] {
        let bytes = [UInt8](data)
        let count = bytes.count
        guard count >= 22 else { return [:] }

        func readU16(_ offset: Int) -> Int {
            Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
        }
        func readU32(_ offset: Int) -> Int {
            Int(bytes[offset])
                | (Int(bytes[offset + 1]) << 8)
                | (Int(bytes[offset + 2]) << 16)
                | (Int(bytes[offset + 3]) << 24)
        }

        // Locate End of Central Directory (0x06054b50) from end
        let searchStart = max(0, count - 65_557)
        var eocdOffset = -1
        var idx = count - 22
        while idx >= searchStart {
            if bytes[idx] == 0x50 && bytes[idx + 1] == 0x4B && bytes[idx + 2] == 0x05 && bytes[idx + 3] == 0x06 {
                eocdOffset = idx
                break
            }
            idx -= 1
        }
        guard eocdOffset >= 0 else { return [:] }

        let cdCount = readU16(eocdOffset + 10)
        let cdOffset = readU32(eocdOffset + 16)
        guard cdOffset >= 0, cdOffset < count else { return [:] }

        var result: [String: Data] = [:]
        var pos = cdOffset

        for _ in 0..<cdCount {
            guard pos + 46 <= count else { break }
            guard bytes[pos] == 0x50 && bytes[pos + 1] == 0x4B && bytes[pos + 2] == 0x01 && bytes[pos + 3] == 0x02 else {
                break
            }

            let method = readU16(pos + 10)
            let compSize = readU32(pos + 20)
            let nameLen = readU16(pos + 28)
            let extraLen = readU16(pos + 30)
            let commentLen = readU16(pos + 32)
            let localOffset = readU32(pos + 42)

            guard pos + 46 + nameLen <= count else { break }
            let nameSlice = Data(bytes[(pos + 46)..<(pos + 46 + nameLen)])
            let entryName = (String(data: nameSlice, encoding: .utf8) ?? "").lowercased()

            pos += 46 + nameLen + extraLen + commentLen

            // Only decompress XML files we actually need
            let needed = entryName == "xl/sharedstrings.xml"
                || (entryName.hasPrefix("xl/worksheets/sheet") && entryName.hasSuffix(".xml"))
            guard needed, localOffset + 30 <= count else { continue }
            guard bytes[localOffset] == 0x50 && bytes[localOffset + 1] == 0x4B && bytes[localOffset + 2] == 0x03 && bytes[localOffset + 3] == 0x04 else {
                continue
            }

            let localNameLen = readU16(localOffset + 26)
            let localExtraLen = readU16(localOffset + 28)
            let dataStart = localOffset + 30 + localNameLen + localExtraLen
            let dataEnd = dataStart + compSize
            guard dataStart >= 0, dataEnd <= count, dataEnd >= dataStart else { continue }

            let payload = Data(bytes[dataStart..<dataEnd])
            if method == 0 {
                result[entryName] = payload
            } else if method == 8 {
                if let inflated = try? (payload as NSData).decompressed(using: .zlib) as Data {
                    result[entryName] = inflated
                }
            }
        }

        return result
    }

    // MARK: - Build Preview with Auto-Category, Account & Deduplication

    private static func buildPreview(
        rows: [[String]],
        filename: String,
        categories: [Category],
        accounts: [AssetAccount],
        existingTransactions: [Transaction]
    ) throws -> BillImportPreview {
        let previewBannerText = rows.prefix(25).map { $0.joined(separator: " ") }.joined(separator: "\n")
        var source: BillImportSource = .generic
        if previewBannerText.contains("微信支付") || filename.contains("微信") {
            source = .wechat
        } else if previewBannerText.contains("支付宝") || filename.lowercased().contains("alipay") || filename.contains("支付宝") {
            source = .alipay
        }

        // Find table header row
        var headerIndex = -1
        var colTime = -1
        var colDir = -1
        var colAmount = -1
        var colCounterparty = -1
        var colProduct = -1
        var colPayMethod = -1
        var colStatus = -1
        var colOrderId = -1
        var colNote = -1
        var colOrigCategory = -1

        for (idx, row) in rows.enumerated() {
            let cleaned = row.map { cleanCell($0) }
            let tIdx = cleaned.firstIndex(where: { $0.contains("交易时间") || $0 == "时间" })
            let dIdx = cleaned.firstIndex(where: { $0 == "收/支" || $0.contains("收/支") || $0 == "收支" })
            let aIdx = cleaned.firstIndex(where: { $0.contains("金额") })

            if let tIdx, let dIdx, let aIdx {
                headerIndex = idx
                colTime = tIdx
                colDir = dIdx
                colAmount = aIdx
                colCounterparty = cleaned.firstIndex(where: { $0.contains("交易对方") || $0.contains("商户") }) ?? -1
                colProduct = cleaned.firstIndex(where: { $0 == "商品" || $0.contains("商品说明") || $0.contains("商品名称") }) ?? -1
                colPayMethod = cleaned.firstIndex(where: { $0.contains("支付方式") || $0.contains("收/付款方式") }) ?? -1
                colStatus = cleaned.firstIndex(where: { $0.contains("当前状态") || $0.contains("交易状态") }) ?? -1
                colOrderId = cleaned.firstIndex(where: { $0.contains("交易单号") || $0.contains("交易订单号") }) ?? -1
                colNote = cleaned.firstIndex(where: { $0 == "备注" }) ?? -1
                colOrigCategory = cleaned.firstIndex(where: { $0.contains("交易分类") || $0.contains("交易类型") }) ?? -1

                if source == .generic {
                    if cleaned.contains(where: { $0.contains("交易分类") || $0.contains("收/付款方式") }) {
                        source = .alipay
                    } else if cleaned.contains(where: { $0.contains("金额(元)") || $0 == "商品" }) {
                        source = .wechat
                    }
                }
                break
            }
        }

        guard headerIndex >= 0 else { throw BillImportError.noHeaderFound }

        let wechatAccountId = accounts.first(where: { $0.name.contains("微信") })?.id
        let alipayAccountId = accounts.first(where: { $0.name.contains("支付宝") })?.id

        var existingOrderIds = Set(existingTransactions.compactMap { $0.externalOrderId?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
        var newTransactions: [Transaction] = []
        var duplicateCount = 0
        var skippedCount = 0

        for rowIdx in (headerIndex + 1)..<rows.count {
            let row = rows[rowIdx]
            let maxRequired = max(colTime, colDir, colAmount)
            if row.count <= maxRequired { continue }

            let rawTime = cleanCell(row[colTime])
            let rawDir = cleanCell(row[colDir])
            let rawAmount = cleanCell(row[colAmount])

            if rawTime.isEmpty && rawAmount.isEmpty { continue }

            let txType: TransactionType
            if rawDir == "支出" {
                txType = .expense
            } else if rawDir == "收入" {
                txType = .income
            } else {
                // Skip "不计收支" / "/" / neutral transfers
                skippedCount += 1
                continue
            }

            let status = colStatus >= 0 && colStatus < row.count ? cleanCell(row[colStatus]) : ""
            if status.contains("失败") || status.contains("关闭") || status.contains("撤单") || status.contains("未支付") {
                skippedCount += 1
                continue
            }

            guard let amount = parseAmount(rawAmount), amount > 0 else {
                skippedCount += 1
                continue
            }
            guard let date = parseDate(rawTime) else {
                skippedCount += 1
                continue
            }

            let counterparty = colCounterparty >= 0 && colCounterparty < row.count ? cleanCell(row[colCounterparty]) : ""
            let product = colProduct >= 0 && colProduct < row.count ? cleanCell(row[colProduct]) : ""
            let payMethod = colPayMethod >= 0 && colPayMethod < row.count ? cleanCell(row[colPayMethod]) : ""
            let origCat = colOrigCategory >= 0 && colOrigCategory < row.count ? cleanCell(row[colOrigCategory]) : ""
            let rowNote = colNote >= 0 && colNote < row.count ? cleanCell(row[colNote]) : ""
            let orderId = colOrderId >= 0 && colOrderId < row.count ? cleanCell(row[colOrderId]) : ""

            // Build concise note
            var noteParts: [String] = []
            if !counterparty.isEmpty && counterparty != "/" {
                noteParts.append(counterparty)
            }
            if !product.isEmpty && product != "/" && product != counterparty && !product.hasPrefix("商户消费") {
                let shortProd = product.count > 18 ? String(product.prefix(18)) : product
                noteParts.append(shortProd)
            }
            if noteParts.isEmpty && !rowNote.isEmpty && rowNote != "/" {
                noteParts.append(rowNote)
            }
            var finalNote = noteParts.joined(separator: "·")
            if finalNote.count > 30 {
                finalNote = String(finalNote.prefix(30))
            }

            // Deduplication check
            if !orderId.isEmpty && existingOrderIds.contains(orderId) {
                duplicateCount += 1
                continue
            }
            let fuzzyDup = existingTransactions.contains { old in
                old.type == txType
                    && abs(old.amount - amount) < 0.005
                    && abs(old.date.timeIntervalSince(date)) < 60
                    && (old.note == finalNote || finalNote.isEmpty)
            } || newTransactions.contains { added in
                added.type == txType
                    && abs(added.amount - amount) < 0.005
                    && abs(added.date.timeIntervalSince(date)) < 60
                    && (!orderId.isEmpty && added.externalOrderId == orderId)
            }
            if fuzzyDup {
                duplicateCount += 1
                continue
            }

            if !orderId.isEmpty {
                existingOrderIds.insert(orderId)
            }

            // Match category & account
            let hintText = "\(origCat) \(counterparty) \(product) \(rowNote)"
            let catId = PaymentScreenshotParser.matchCategory(
                merchant: counterparty,
                fullText: hintText,
                type: txType,
                categories: categories
            )

            let matchedAcc = PaymentScreenshotParser.matchAccount(fullText: payMethod, accounts: accounts)
            let defaultAcc: String? = (source == .wechat) ? wechatAccountId : (source == .alipay ? alipayAccountId : nil)
            let finalAccId = matchedAcc ?? defaultAcc

            let tx = Transaction(
                amount: amount,
                type: txType,
                categoryId: catId,
                accountId: finalAccId,
                note: finalNote,
                date: date,
                externalOrderId: orderId.isEmpty ? nil : orderId
            )
            newTransactions.append(tx)
        }

        if newTransactions.isEmpty && duplicateCount == 0 {
            throw BillImportError.noValidRows
        }

        newTransactions.sort { $0.date > $1.date }
        return BillImportPreview(
            source: source,
            filename: filename,
            newTransactions: newTransactions,
            duplicateCount: duplicateCount,
            skippedCount: skippedCount
        )
    }

    private static func cleanCell(_ raw: String) -> String {
        raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}\t")))
    }

    private static func parseAmount(_ raw: String) -> Double? {
        let cleaned = raw
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: "￥", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "元", with: "")
            .replacingOccurrences(of: "+", with: "")
            .replacingOccurrences(of: "-", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let v = Double(cleaned) else { return nil }
        return (abs(v) * 100).rounded() / 100
    }

    private static func parseDate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Handle Excel serial date (e.g. 45321.5241)
        if let serial = Double(trimmed), serial > 25000 && serial < 90000 {
            let base = DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone.current, year: 1899, month: 12, day: 30)
            if let origin = base.date {
                return origin.addingTimeInterval(serial * 86400.0)
            }
        }

        let formats = [
            "yyyy-MM-dd HH:mm:ss",
            "yyyy/MM/dd HH:mm:ss",
            "yyyy-MM-dd HH:mm",
            "yyyy/MM/dd HH:mm",
            "yyyy-MM-dd",
            "yyyy/MM/dd"
        ]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        for fmt in formats {
            formatter.dateFormat = fmt
            if let d = formatter.date(from: trimmed) {
                return d
            }
        }
        return nil
    }
}

// MARK: - Minimal XML Parsers for XLSX

private final class SharedStringsXMLParser: NSObject, XMLParserDelegate {
    private var strings: [String] = []
    private var insideSI = false
    private var insideT = false
    private var currentText = ""

    static func parse(_ data: Data) -> [String] {
        let delegate = SharedStringsXMLParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.strings
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = elementName.lowercased()
        if name == "si" || name.hasSuffix(":si") {
            insideSI = true
            currentText = ""
        } else if insideSI && (name == "t" || name.hasSuffix(":t")) {
            insideT = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if insideT {
            currentText.append(string)
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let name = elementName.lowercased()
        if name == "t" || name.hasSuffix(":t") {
            insideT = false
        } else if name == "si" || name.hasSuffix(":si") {
            strings.append(currentText)
            insideSI = false
        }
    }
}

private final class WorksheetXMLParser: NSObject, XMLParserDelegate {
    private let sharedStrings: [String]
    private var rows: [[String]] = []
    private var currentRow: [Int: String] = [:]
    private var currentColIndex: Int = 0
    private var currentCellType: String = ""
    private var currentValue: String = ""
    private var captureValue = false
    private var maxColInRow = -1

    init(sharedStrings: [String]) {
        self.sharedStrings = sharedStrings
    }

    static func parse(_ data: Data, sharedStrings: [String]) -> [[String]] {
        let delegate = WorksheetXMLParser(sharedStrings: sharedStrings)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.rows
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = elementName.lowercased()
        if name == "row" || name.hasSuffix(":row") {
            currentRow = [:]
            maxColInRow = -1
        } else if name == "c" || name.hasSuffix(":c") {
            currentCellType = attributeDict["t"] ?? ""
            currentValue = ""
            if let ref = attributeDict["r"], let col = Self.columnIndex(from: ref) {
                currentColIndex = col
            } else {
                currentColIndex = maxColInRow + 1
            }
            if currentColIndex > maxColInRow {
                maxColInRow = currentColIndex
            }
        } else if name == "v" || name == "t" || name.hasSuffix(":v") || name.hasSuffix(":t") {
            captureValue = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if captureValue {
            currentValue.append(string)
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let name = elementName.lowercased()
        if name == "v" || name == "t" || name.hasSuffix(":v") || name.hasSuffix(":t") {
            captureValue = false
        } else if name == "c" || name.hasSuffix(":c") {
            let resolved: String
            if currentCellType == "s", let idx = Int(currentValue.trimmingCharacters(in: .whitespacesAndNewlines)), idx >= 0 && idx < sharedStrings.count {
                resolved = sharedStrings[idx]
            } else {
                resolved = currentValue
            }
            currentRow[currentColIndex] = resolved
        } else if name == "row" || name.hasSuffix(":row") {
            if maxColInRow >= 0 {
                var arr = Array(repeating: "", count: maxColInRow + 1)
                for (col, val) in currentRow {
                    arr[col] = val
                }
                rows.append(arr)
            }
        }
    }

    private static func columnIndex(from cellRef: String) -> Int? {
        var result = 0
        var hasLetter = false
        for scalar in cellRef.uppercased().unicodeScalars {
            if scalar.value >= 65 && scalar.value <= 90 {
                hasLetter = true
                result = result * 26 + Int(scalar.value - 64)
            } else {
                break
            }
        }
        return hasLetter ? (result - 1) : nil
    }
}
