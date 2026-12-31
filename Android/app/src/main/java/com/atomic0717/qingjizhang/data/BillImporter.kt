package com.atomic0717.qingjizhang.data

import android.util.Xml
import org.xmlpull.v1.XmlPullParser
import java.io.ByteArrayInputStream
import java.nio.charset.Charset
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.zip.ZipInputStream
import kotlin.math.abs

enum class BillImportSource(val label: String) {
    WECHAT("微信支付账单"),
    ALIPAY("支付宝账单"),
    GENERIC("外部账单")
}

data class BillImportPreview(
    val source: BillImportSource,
    val filename: String,
    val newTransactions: List<Transaction>,
    val duplicateCount: Int,
    val skippedCount: Int
) {
    val totalExpense: Double get() = newTransactions.filter { it.type == TransactionType.EXPENSE }.sumOf { it.amount }
    val totalIncome: Double get() = newTransactions.filter { it.type == TransactionType.INCOME }.sumOf { it.amount }
}

object BillImporter {

    fun parse(
        bytes: ByteArray,
        filename: String,
        categories: List<Category>,
        accounts: List<AssetAccount>,
        existingTransactions: List<Transaction>
    ): BillImportPreview {
        val lower = filename.lowercase()
        val isZip = bytes.size >= 4 && bytes[0] == 0x50.toByte() && bytes[1] == 0x4B.toByte()

        val rows: List<List<String>> = if (lower.endsWith(".xlsx") || isZip) {
            parseXlsx(bytes)
        } else {
            val text = decodeText(bytes)
            parseCsv(text)
        }

        return buildPreview(rows, filename, categories, accounts, existingTransactions)
    }

    private fun decodeText(bytes: ByteArray): String {
        val clean = if (bytes.size >= 3 &&
            bytes[0] == 0xEF.toByte() &&
            bytes[1] == 0xBB.toByte() &&
            bytes[2] == 0xBF.toByte()
        ) {
            bytes.copyOfRange(3, bytes.size)
        } else {
            bytes
        }

        val utf8 = String(clean, Charsets.UTF_8)
        // If UTF-8 decoding produced replacement characters (Alipay GBK CSV), switch to GB18030
        if (!utf8.contains('\uFFFD')) {
            return utf8
        }
        return try {
            String(clean, Charset.forName("GB18030"))
        } catch (_: Exception) {
            try {
                String(clean, Charset.forName("GBK"))
            } catch (_: Exception) {
                utf8
            }
        }
    }

    private fun parseCsv(content: String): List<List<String>> {
        val rows = mutableListOf<List<String>>()
        var row = mutableListOf<String>()
        val field = StringBuilder()
        var inQuotes = false
        var i = 0
        val n = content.length

        while (i < n) {
            val ch = content[i]
            if (inQuotes) {
                if (ch == '"') {
                    if (i + 1 < n && content[i + 1] == '"') {
                        field.append('"')
                        i++
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                when (ch) {
                    '"' -> inQuotes = true
                    ',' -> {
                        row.add(field.toString())
                        field.clear()
                    }
                    '\r' -> {
                        if (i + 1 < n && content[i + 1] == '\n') i++
                        row.add(field.toString())
                        rows.add(row)
                        row = mutableListOf()
                        field.clear()
                    }
                    '\n' -> {
                        row.add(field.toString())
                        rows.add(row)
                        row = mutableListOf()
                        field.clear()
                    }
                    else -> field.append(ch)
                }
            }
            i++
        }
        if (field.isNotEmpty() || row.isNotEmpty()) {
            row.add(field.toString())
            rows.add(row)
        }
        return rows
    }

    private fun parseXlsx(bytes: ByteArray): List<List<String>> {
        var sharedStringsXml: ByteArray? = null
        var sheetXml: ByteArray? = null

        ZipInputStream(ByteArrayInputStream(bytes)).use { zis ->
            var entry = zis.nextEntry
            while (entry != null) {
                val name = entry.name.lowercase()
                if (name == "xl/sharedstrings.xml") {
                    sharedStringsXml = zis.readBytes()
                } else if (name == "xl/worksheets/sheet1.xml" || (sheetXml == null && name.startsWith("xl/worksheets/sheet") && name.endsWith(".xml"))) {
                    sheetXml = zis.readBytes()
                }
                zis.closeEntry()
                entry = zis.nextEntry
            }
        }

        val sheetBytes = sheetXml ?: throw IllegalArgumentException("无法解析该 .xlsx 文件，请确认未加密且文件完整。")
        val sharedStrings = sharedStringsXml?.let { parseSharedStrings(it) } ?: emptyList()
        return parseWorksheet(sheetBytes, sharedStrings)
    }

    private fun parseSharedStrings(xmlBytes: ByteArray): List<String> {
        val result = mutableListOf<String>()
        val parser = Xml.newPullParser()
        parser.setInput(ByteArrayInputStream(xmlBytes), "UTF-8")
        var event = parser.eventType
        var insideSi = false
        val buf = StringBuilder()

        while (event != XmlPullParser.END_DOCUMENT) {
            when (event) {
                XmlPullParser.START_TAG -> {
                    val tag = parser.name.lowercase()
                    if (tag == "si") {
                        insideSi = true
                        buf.clear()
                    } else if (insideSi && tag == "t") {
                        buf.append(parser.nextText())
                    }
                }
                XmlPullParser.END_TAG -> {
                    if (parser.name.lowercase() == "si") {
                        result.add(buf.toString())
                        insideSi = false
                    }
                }
            }
            event = parser.next()
        }
        return result
    }

    private fun parseWorksheet(xmlBytes: ByteArray, sharedStrings: List<String>): List<List<String>> {
        val rows = mutableListOf<List<String>>()
        val parser = Xml.newPullParser()
        parser.setInput(ByteArrayInputStream(xmlBytes), "UTF-8")
        var event = parser.eventType

        var currentRow = mutableMapOf<Int, String>()
        var maxCol = -1
        var curCol = 0
        var cellType = ""
        var cellVal = ""

        while (event != XmlPullParser.END_DOCUMENT) {
            when (event) {
                XmlPullParser.START_TAG -> {
                    when (parser.name.lowercase()) {
                        "row" -> {
                            currentRow = mutableMapOf()
                            maxCol = -1
                        }
                        "c" -> {
                            cellType = parser.getAttributeValue(null, "t").orEmpty()
                            cellVal = ""
                            val ref = parser.getAttributeValue(null, "r")
                            curCol = ref?.let { colIndexFromRef(it) } ?: (maxCol + 1)
                            if (curCol > maxCol) maxCol = curCol
                        }
                        "v", "t" -> {
                            cellVal += parser.nextText()
                        }
                    }
                }
                XmlPullParser.END_TAG -> {
                    when (parser.name.lowercase()) {
                        "c" -> {
                            val resolved = if (cellType == "s") {
                                val idx = cellVal.trim().toIntOrNull()
                                if (idx != null && idx in sharedStrings.indices) sharedStrings[idx] else cellVal
                            } else {
                                cellVal
                            }
                            currentRow[curCol] = resolved
                        }
                        "row" -> {
                            if (maxCol >= 0) {
                                val arr = MutableList(maxCol + 1) { "" }
                                currentRow.forEach { (c, v) -> arr[c] = v }
                                rows.add(arr)
                            }
                        }
                    }
                }
            }
            event = parser.next()
        }
        return rows
    }

    private fun colIndexFromRef(ref: String): Int? {
        var idx = 0
        var found = false
        for (ch in ref.uppercase()) {
            if (ch in 'A'..'Z') {
                found = true
                idx = idx * 26 + (ch - 'A' + 1)
            } else break
        }
        return if (found) idx - 1 else null
    }

    private fun buildPreview(
        rows: List<List<String>>,
        filename: String,
        categories: List<Category>,
        accounts: List<AssetAccount>,
        existingTransactions: List<Transaction>
    ): BillImportPreview {
        val banner = rows.take(25).joinToString("\n") { it.joinToString(" ") }
        var source = when {
            banner.contains("微信支付") || filename.contains("微信") -> BillImportSource.WECHAT
            banner.contains("支付宝") || filename.lowercase().contains("alipay") || filename.contains("支付宝") -> BillImportSource.ALIPAY
            else -> BillImportSource.GENERIC
        }

        var headerIdx = -1
        var colTime = -1
        var colDir = -1
        var colAmount = -1
        var colCounterparty = -1
        var colProduct = -1
        var colPayMethod = -1
        var colStatus = -1
        var colOrderId = -1
        var colNote = -1
        var colOrigCat = -1

        for ((idx, row) in rows.withIndex()) {
            val cleaned = row.map { cleanCell(it) }
            val tIdx = cleaned.indexOfFirst { it.contains("交易时间") || it == "时间" }
            val dIdx = cleaned.indexOfFirst { it == "收/支" || it.contains("收/支") || it == "收支" }
            val aIdx = cleaned.indexOfFirst { it.contains("金额") }
            if (tIdx >= 0 && dIdx >= 0 && aIdx >= 0) {
                headerIdx = idx
                colTime = tIdx
                colDir = dIdx
                colAmount = aIdx
                colCounterparty = cleaned.indexOfFirst { it.contains("交易对方") || it.contains("商户") }
                colProduct = cleaned.indexOfFirst { it == "商品" || it.contains("商品说明") || it.contains("商品名称") }
                colPayMethod = cleaned.indexOfFirst { it.contains("支付方式") || it.contains("收/付款方式") }
                colStatus = cleaned.indexOfFirst { it.contains("当前状态") || it.contains("交易状态") }
                colOrderId = cleaned.indexOfFirst { it.contains("交易单号") || it.contains("交易订单号") }
                colNote = cleaned.indexOfFirst { it == "备注" }
                colOrigCat = cleaned.indexOfFirst { it.contains("交易分类") || it.contains("交易类型") }

                if (source == BillImportSource.GENERIC) {
                    if (cleaned.any { it.contains("交易分类") || it.contains("收/付款方式") }) source = BillImportSource.ALIPAY
                    else if (cleaned.any { it.contains("金额(元)") || it == "商品" }) source = BillImportSource.WECHAT
                }
                break
            }
        }

        if (headerIdx < 0) {
            throw IllegalArgumentException("未识别到微信或支付宝账单表头（需包含「交易时间」「收/支」「金额」列）。")
        }

        val wechatAccId = accounts.firstOrNull { it.name.contains("微信") }?.id
        val alipayAccId = accounts.firstOrNull { it.name.contains("支付宝") }?.id

        val existingOrderIds = existingTransactions.mapNotNull { it.externalOrderId?.trim()?.ifBlank { null } }.toMutableSet()
        val newList = mutableListOf<Transaction>()
        var duplicateCount = 0
        var skippedCount = 0

        for (r in (headerIdx + 1) until rows.size) {
            val row = rows[r]
            if (row.size <= maxOf(colTime, colDir, colAmount)) continue
            val rawTime = cleanCell(row[colTime])
            val rawDir = cleanCell(row[colDir])
            val rawAmount = cleanCell(row[colAmount])
            if (rawTime.isEmpty() && rawAmount.isEmpty()) continue

            val txType = when (rawDir) {
                "支出" -> TransactionType.EXPENSE
                "收入" -> TransactionType.INCOME
                else -> {
                    skippedCount++
                    continue
                }
            }

            val status = if (colStatus in row.indices) cleanCell(row[colStatus]) else ""
            if (status.contains("失败") || status.contains("关闭") || status.contains("撤单") || status.contains("未支付")) {
                skippedCount++
                continue
            }

            val amount = parseAmount(rawAmount)
            val dateMillis = parseDateMillis(rawTime)
            if (amount == null || amount <= 0.0 || dateMillis == null) {
                skippedCount++
                continue
            }

            val counterparty = if (colCounterparty in row.indices) cleanCell(row[colCounterparty]) else ""
            val product = if (colProduct in row.indices) cleanCell(row[colProduct]) else ""
            val payMethod = if (colPayMethod in row.indices) cleanCell(row[colPayMethod]) else ""
            val origCat = if (colOrigCat in row.indices) cleanCell(row[colOrigCat]) else ""
            val rowNote = if (colNote in row.indices) cleanCell(row[colNote]) else ""
            val orderId = if (colOrderId in row.indices) cleanCell(row[colOrderId]) else ""

            val parts = mutableListOf<String>()
            if (counterparty.isNotEmpty() && counterparty != "/") parts.add(counterparty)
            if (product.isNotEmpty() && product != "/" && product != counterparty && !product.startsWith("商户消费")) {
                parts.add(product.take(18))
            }
            if (parts.isEmpty() && rowNote.isNotEmpty() && rowNote != "/") parts.add(rowNote)
            val finalNote = parts.joinToString("·").take(30)

            if (orderId.isNotEmpty() && orderId in existingOrderIds) {
                duplicateCount++
                continue
            }
            val fuzzyDup = existingTransactions.any { old ->
                old.type == txType &&
                    abs(old.amount - amount) < 0.005 &&
                    abs(old.dateMillis - dateMillis) < 60_000L &&
                    (old.note == finalNote || finalNote.isEmpty())
            } || newList.any { added ->
                added.type == txType &&
                    abs(added.amount - amount) < 0.005 &&
                    abs(added.dateMillis - dateMillis) < 60_000L &&
                    orderId.isNotEmpty() && added.externalOrderId == orderId
            }
            if (fuzzyDup) {
                duplicateCount++
                continue
            }
            if (orderId.isNotEmpty()) existingOrderIds.add(orderId)

            val hint = "$origCat $counterparty $product $rowNote"
            val catId = PaymentTextParser.matchCategory(counterparty, hint, txType, categories)
            val matchedAcc = PaymentTextParser.matchAccount(payMethod, accounts)
            val fallbackAcc = when (source) {
                BillImportSource.WECHAT -> wechatAccId
                BillImportSource.ALIPAY -> alipayAccId
                BillImportSource.GENERIC -> null
            }

            newList.add(
                Transaction(
                    amount = amount,
                    type = txType,
                    categoryId = catId,
                    accountId = matchedAcc ?: fallbackAcc,
                    note = finalNote,
                    dateMillis = dateMillis,
                    externalOrderId = orderId.ifBlank { null }
                )
            )
        }

        if (newList.isEmpty() && duplicateCount == 0) {
            throw IllegalArgumentException("账单中未找到可导入的有效收支记录。")
        }

        return BillImportPreview(
            source = source,
            filename = filename,
            newTransactions = newList.sortedByDescending { it.dateMillis },
            duplicateCount = duplicateCount,
            skippedCount = skippedCount
        )
    }

    private fun cleanCell(raw: String): String =
        raw.trim(' ', '\t', '\r', '\n', '\uFEFF')

    private fun parseAmount(raw: String): Double? {
        val cleaned = raw.replace("¥", "")
            .replace("￥", "")
            .replace(",", "")
            .replace("元", "")
            .replace("+", "")
            .replace("-", "")
            .trim()
        val v = cleaned.toDoubleOrNull() ?: return null
        return roundMoney(abs(v))
    }

    private fun parseDateMillis(raw: String): Long? {
        val t = raw.trim()
        if (t.isEmpty()) return null
        val zone = ZoneId.systemDefault()

        // Excel serial date
        t.toDoubleOrNull()?.let { serial ->
            if (serial > 25000.0 && serial < 90000.0) {
                val origin = LocalDate.of(1899, 12, 30).atStartOfDay(zone).toInstant().toEpochMilli()
                return origin + (serial * 86_400_000.0).toLong()
            }
        }

        val dtFormats = listOf(
            "yyyy-MM-dd HH:mm:ss",
            "yyyy/MM/dd HH:mm:ss",
            "yyyy-MM-dd HH:mm",
            "yyyy/MM/dd HH:mm"
        )
        for (pattern in dtFormats) {
            try {
                val dt = LocalDateTime.parse(t, DateTimeFormatter.ofPattern(pattern))
                return dt.atZone(zone).toInstant().toEpochMilli()
            } catch (_: Exception) {
            }
        }
        val dFormats = listOf("yyyy-MM-dd", "yyyy/MM/dd")
        for (pattern in dFormats) {
            try {
                val d = LocalDate.parse(t, DateTimeFormatter.ofPattern(pattern))
                return d.atTime(12, 0).atZone(zone).toInstant().toEpochMilli()
            } catch (_: Exception) {
            }
        }
        return null
    }
}
