package com.atomic0717.qingjizhang.data

import kotlin.math.abs

object PaymentTextParser {
    private val adBoundaryKeywords = listOf(
        "恭喜你获得", "恭喜获得", "做任务领", "今日已碰出", "高德扫街榜",
        "推荐这家店", "评价本店", "支付有礼", "摇一摇", "去看看", "去领取",
        "立即领取", "免费领", "下一单立", "购卡得", "猜你喜欢", "精选推荐",
        "专属福利", "团购红包", "领红包", "点击领取", "附近优惠", "买单立减",
        "步行", "距您", "邀你反馈", "红包金额可叠加", "立即抢"
    )
    private val hardIgnoredKeywords = listOf(
        "单号", "订单号", "编号", "余额", "剩余", "可用", "原价", "积分",
        "尾号", "卡号", "电话", "热线", "客服", "金币", "能量", "葵花籽",
        "米", "分钟", "小时", "公里"
    )
    private val discountKeywords = listOf(
        "优惠", "立减", "减免", "满减", "抵扣", "折扣", "红包抵", "返现", "省", "代金券", "立省", "优惠券"
    )
    private val discountExactPrevLabels = setOf(
        "券", "优惠", "优惠券", "红包", "立减", "满减", "折扣", "抵扣", "代金券", "积分抵扣"
    )
    private val positiveKeywords = listOf(
        "实付", "实际支付", "付款金额", "支付金额", "应付", "合计", "总计", "金额", "消费", "支付成功", "付款成功"
    )
    private val successHeaders = listOf("支付成功", "付款成功", "收款成功", "交易成功", "扣款成功")
    private val amountRegex = Regex("""(?:[¥￥·•\*]|RMB|CNY)?\s*([+-]?\s*\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)""", RegexOption.IGNORE_CASE)

    fun parse(text: String, categories: List<Category>, accounts: List<AssetAccount>): ParsedDraft {
        val rawLines = text.lines().map { it.trim() }.filter { it.isNotEmpty() }
        if (rawLines.isEmpty()) {
            return ParsedDraft(null, TransactionType.EXPENSE, "exp_other", null, "", emptyList(), "", "剪贴板为空，请复制支付文字后再试")
        }

        val normalizedLines = rawLines.map { normalizeToSimplified(it) }
        val coreLines = trimAdSection(normalizedLines)
        val coreText = coreLines.joinToString("\n")

        val amountResult = extractBestAmount(coreLines)
        val type = detectType(coreText, amountResult?.lineText)
        val paymentMethod = extractPaymentMethod(coreLines)
        val candidates = extractCandidateNotes(coreLines, amountResult?.lineIndex, paymentMethod)
        val primaryMerchant = candidates.firstOrNull().orEmpty()

        val catId = matchCategory(primaryMerchant, coreText, type, categories)
        val accId = matchAccount(paymentMethod, coreText, accounts)

        val catName = categories.firstOrNull { it.id == catId }?.name
        val accName = accounts.firstOrNull { it.id == accId }?.name

        val summary = if (amountResult != null) {
            val parts = mutableListOf(Formatters.currency(amountResult.value))
            if (catName != null) parts.add(catName)
            if (accName != null) parts.add(accName)
            "已从文字识别 ${parts.joinToString(" · ")}，请核对后保存"
        } else {
            "未定位到实付金额，请核对金额后保存"
        }

        // Leave note empty by default; expose clean candidateNotes for 1-tap user picker
        return ParsedDraft(
            amount = amountResult?.value,
            type = type,
            categoryId = catId,
            accountId = accId,
            note = "",
            candidateNotes = candidates,
            rawText = rawLines.joinToString("\n"),
            summary = summary
        )
    }

    private fun normalizeToSimplified(s: String): String = s
        .replace("回首頁", "回首页")
        .replace("花唄", "花呗")
        .replace("餘額寶", "余额宝")
        .replace("餘額", "余额")
        .replace("零錢", "零钱")
        .replace("銀行", "银行")
        .replace("儲蓄卡", "储蓄卡")
        .replace("借記卡", "借记卡")
        .replace("支付寶", "支付宝")
        .replace("優惠", "优惠")
        .replace("實付", "实付")
        .replace("交易方式", "交易方式")
        .replace("獲得", "获得")

    private fun trimAdSection(lines: List<String>): List<String> {
        val result = mutableListOf<String>()
        for ((idx, line) in lines.withIndex()) {
            if (idx >= 2 && adBoundaryKeywords.any { line.contains(it) }) break
            result.add(line)
        }
        return if (result.isEmpty()) lines else result
    }

    private data class AmountHit(val value: Double, val lineIndex: Int, val lineText: String, var score: Double)

    private fun extractBestAmount(lines: List<String>): AmountHit? {
        val successHeaderIdx = lines.indexOfFirst { line -> successHeaders.any { line.contains(it) } }
            .takeIf { it >= 0 }

        val candidates = mutableListOf<AmountHit>()
        val discounts = mutableListOf<Double>()

        lines.forEachIndexed { idx, line ->
            val trimmed = line.trim()
            val prevText = lines.getOrNull(idx - 1)?.trim().orEmpty()

            if (line.contains(":") && !line.contains("¥") && !line.contains("￥") && !line.contains("金额") && !line.contains("实付")) return@forEachIndexed
            if (line.contains("年") && line.contains("月") && line.contains("日")) return@forEachIndexed
            if (hardIgnoredKeywords.any { line.contains(it) }) return@forEachIndexed

            val isMinusCurrency = trimmed.startsWith("-¥") || trimmed.startsWith("- ¥")
                || trimmed.startsWith("-￥") || trimmed.startsWith("- ￥")
                || trimmed.startsWith("－¥") || trimmed.startsWith("－ ¥")
                || trimmed.startsWith("-·") || trimmed.startsWith("- ·")
            val prevIsDiscount = prevText in discountExactPrevLabels || discountKeywords.any { prevText.contains(it) }
            val lineIsDiscount = discountKeywords.any { line.contains(it) } || prevIsDiscount

            for (m in amountRegex.findAll(line)) {
                val full = m.value
                val rawNum = m.groupValues[1].replace(",", "").replace(" ", "").replace("+", "").replace("-", "")
                val value = rawNum.toDoubleOrNull() ?: continue
                if (value < 0.01 || value > 999999.99 || rawNum.length > 10) continue
                val roundedVal = roundMoney(value)

                if (lineIsDiscount || (isMinusCurrency && (successHeaderIdx == null || idx > successHeaderIdx + 2))) {
                    discounts.add(roundedVal)
                    continue
                }

                val hasTrueCurrency = full.contains("¥") || full.contains("￥") || full.uppercase().contains("RMB") || full.uppercase().contains("CNY") || line.contains("元")
                val hasCorruptedCurrency = full.contains("·") || full.contains("•") || full.contains("*")
                val hasDec = rawNum.contains(".")
                val hasTwoDec = hasDec && rawNum.substringAfter(".").length == 2
                if (!hasTrueCurrency && !hasDec) continue
                if (line.contains("%") && !hasTrueCurrency) continue

                val stripped = line.replace(Regex("[¥￥·•*元+,\\-\\s]"), "")
                val isStandalone = stripped.toDoubleOrNull() != null

                var score = 0.0
                if (hasTrueCurrency) score += 40.0
                else if (hasCorruptedCurrency && hasDec) score += 36.0
                if (hasTwoDec) score += 24.0 else if (hasDec) score += 10.0
                if (isStandalone) score += 34.0
                if (positiveKeywords.any { line.contains(it) }) score += 34.0

                if (successHeaderIdx != null && idx in (successHeaderIdx + 1)..(successHeaderIdx + 3)) {
                    score += if (isStandalone && (hasDec || hasTrueCurrency)) 95.0 else 45.0
                } else if (idx <= 3 && isStandalone && hasTwoDec) {
                    score += 35.0
                }
                if (idx <= 6) score += (7 - idx) * 3.0

                candidates.add(AmountHit(roundedVal, idx, line, score))
            }
        }

        // Mathematical cross-check: Original - Discount = Paid
        if (discounts.isNotEmpty() && candidates.size >= 2) {
            for (d in discounts) {
                for (i in candidates.indices) {
                    for (j in candidates.indices) {
                        if (i == j) continue
                        val high = candidates[i].value
                        val low = candidates[j].value
                        if (high > low && abs((high - d) - low) < 0.015) {
                            candidates[j].score += 130.0
                            candidates[i].score -= 65.0
                        }
                    }
                }
            }
        }

        return candidates.maxByOrNull { it.score }
    }

    private fun detectType(fullText: String, amountLine: String?): TransactionType {
        val incWords = listOf("收款成功", "已存入零钱", "已存入余额", "收到转账", "收款金额", "退款成功", "已退款", "工资到账")
        val expWords = listOf("支付成功", "付款成功", "实付", "消费", "已支付")
        if (incWords.any { fullText.contains(it) } && expWords.none { fullText.contains(it) }) return TransactionType.INCOME
        if (amountLine?.trim()?.startsWith("+") == true) return TransactionType.INCOME
        return TransactionType.EXPENSE
    }

    private fun extractPaymentMethod(lines: List<String>): String? {
        val labels = listOf("交易方式", "支付方式", "付款方式", "扣款方式", "收款方式")
        lines.forEachIndexed { idx, line ->
            for (label in labels) {
                if (line.startsWith(label)) {
                    val rem = line.removePrefix(label).trim(' ', ':', '：', '·', '-')
                    if (rem.isNotEmpty()) return rem
                    val next = lines.getOrNull(idx + 1)?.trim().orEmpty()
                    if (next.isNotEmpty() && next.length <= 24) return next
                }
            }
        }
        return null
    }

    fun matchAccount(fullText: String, accounts: List<AssetAccount>): String? =
        matchAccount(null, fullText, accounts)

    fun matchAccount(paymentMethod: String?, fullText: String, accounts: List<AssetAccount>): String? {
        if (accounts.isEmpty()) return null
        fun matchText(source: String): String? {
            val lower = normalizeToSimplified(source).lowercase()
            accounts.sortedByDescending { it.name.length }
                .firstOrNull { it.name.length >= 2 && lower.contains(normalizeToSimplified(it.name).lowercase()) }
                ?.let { return it.id }

            if (lower.contains("花呗")) {
                accounts.firstOrNull { it.name.contains("花呗") }?.let { return it.id }
                accounts.firstOrNull { it.name.contains("支付宝") }?.let { return it.id }
            }
            if (lower.contains("白条")) {
                accounts.firstOrNull { it.name.contains("白条") }?.let { return it.id }
            }
            if (lower.contains("信用卡")) {
                accounts.firstOrNull { it.kind == AccountKind.CREDIT || it.name.contains("信用") }?.let { return it.id }
            }
            if (lower.contains("微信") || lower.contains("零钱")) {
                accounts.firstOrNull { it.name.contains("微信") }?.let { return it.id }
            }
            if (lower.contains("支付宝") || lower.contains("余额宝") || lower.contains("森林能量") || lower.contains("回首页")) {
                accounts.firstOrNull { it.name.contains("支付宝") }?.let { return it.id }
            }
            if (lower.contains("银行") || lower.contains("储蓄卡") || lower.contains("借记卡") || lower.contains("云闪付")) {
                accounts.firstOrNull { it.kind == AccountKind.BANK || it.name.contains("银行") }?.let { return it.id }
            }
            return null
        }

        if (!paymentMethod.isNullOrBlank()) {
            matchText(paymentMethod)?.let { return it }
        }
        return matchText(fullText)
    }

    private fun extractCandidateNotes(lines: List<String>, amtIdx: Int?, paymentMethod: String?): List<String> {
        val out = mutableListOf<String>()
        val seen = HashSet<String>()
        fun add(raw: String) {
            val cleaned = cleanText(raw)
            if (cleaned.length in 2..22 && seen.add(cleaned)) out.add(cleaned)
        }

        val prefixes = listOf("收款方", "商户全称", "商户名称", "商户", "商家", "付款给", "交易对象", "商品说明", "商品")
        lines.forEachIndexed { idx, line ->
            for (p in prefixes) {
                if (line.startsWith(p)) {
                    var rem = line.removePrefix(p).trim(' ', ':', '：', '·', '-')
                    if (rem.isEmpty() && idx + 1 < lines.size) rem = lines[idx + 1].trim()
                    if (isCleanNoteCandidate(rem)) add(rem)
                }
            }
        }

        val order = mutableListOf<Int>()
        if (amtIdx != null) {
            for (off in listOf(1, 2, 3, -1, -2, 4, 5)) {
                val i = amtIdx + off
                if (i in lines.indices && i !in order) order.add(i)
            }
        }
        for (i in lines.indices) if (i !in order) order.add(i)

        for (i in order) {
            if (isCleanNoteCandidate(lines[i])) add(lines[i])
            if (out.size >= 5) break
        }
        if (!paymentMethod.isNullOrBlank() && out.size < 6) add(paymentMethod)
        return out.take(6)
    }

    private fun cleanText(raw: String): String =
        raw.trim().trim('·', '•', '*', '(', ')', '-', '—', '_', '[', ']', '【', '】').trim().take(22)

    private fun isCleanNoteCandidate(raw: String): Boolean {
        val t = cleanText(raw)
        if (t.length !in 2..22) return false
        val exactIgnore = setOf(
            "支付成功", "付款成功", "收款成功", "交易成功", "完成", "确定", "返回",
            "回首页", "返回商家", "查看账单", "账单详情", "微信支付", "支付宝", "云闪付",
            "零钱", "零钱通", "余额", "余额宝", "花呗", "信用卡", "支付方式", "交易方式",
            "付款方式", "当前状态", "支付时间", "交易单号", "商户单号", "券", "优惠", "红包", "备注"
        )
        val containsIgnore = listOf(
            "支付成功", "付款成功", "收款成功", "已优惠", "立减", "单号", "支付时间",
            "支付方式", "交易方式", "付款方式", "查看", "完成", "积分", "优惠券",
            "摇一摇", "有礼", "客服", "保障", "森林能量", "葵花籽", "恭喜", "做任务",
            "红包", "高德扫街", "推荐这家店", "评价本店", "回首页", "步行", "去领取", "去看看"
        )
        if (t in exactIgnore || containsIgnore.any { t.contains(it) }) return false
        if (t.contains("¥") || t.contains("￥") || t.contains(":") || t.contains("：") || t.contains("5G") || t.contains("%")) return false
        val numCheck = t.replace(Regex("[·•*\\-+,\\s]"), "")
        if (numCheck.toDoubleOrNull() != null) return false
        if (t.count { it.isDigit() } > t.length / 2) return false
        return true
    }

    fun matchCategory(merchant: String, fullText: String, type: TransactionType, categories: List<Category>): String {
        val combined = normalizeToSimplified("$merchant $fullText").lowercase()
        val typed = categories.filter { it.type == type }
        typed.firstOrNull { it.isCustom && it.name.isNotEmpty() && combined.contains(it.name.lowercase()) }?.let { return it.id }

        val rules = if (type == TransactionType.EXPENSE) {
            listOf(
                "exp_food" to listOf("餐", "饭", "面", "粉", "炒粉", "火锅", "烧烤", "奶茶", "咖啡", "瑞幸", "星巴克", "麦当劳", "肯德基", "霸王茶姬", "喜茶", "蜜雪", "美团外卖", "饿了么", "食堂", "小吃", "水果"),
                "exp_transport" to listOf("地铁", "公交", "滴滴", "打车", "出行", "高德打车", "哈啰", "单车", "12306", "高铁", "航空", "加油", "充电", "停车"),
                "exp_shopping" to listOf("淘宝", "天猫", "京东", "拼多多", "抖音", "山姆", "盒马", "沃尔玛", "超市", "便利店", "全家", "罗森", "百货", "商城"),
                "exp_daily" to listOf("屈臣氏", "日用", "纸巾", "洗衣", "快递", "顺丰", "菜鸟", "理发"),
                "exp_home" to listOf("水费", "电费", "燃气", "物业", "房租", "宽带", "宜家", "家居"),
                "exp_fun" to listOf("电影", "猫眼", "淘票票", "ktv", "游戏", "steam", "腾讯视频", "爱奇艺", "b站", "哔哩哔哩", "会员", "门票"),
                "exp_health" to listOf("医院", "药房", "药店", "诊所", "体检", "口腔", "医保", "挂号"),
                "exp_study" to listOf("书店", "图书", "课程", "培训", "考试", "文具"),
                "exp_clothes" to listOf("优衣库", "zara", "耐克", "阿迪", "服饰", "鞋", "衣"),
                "exp_telecom" to listOf("移动", "联通", "电信", "话费", "流量", "充值"),
                "exp_social" to listOf("红包", "礼金", "送礼", "鲜花", "人情")
            )
        } else {
            listOf(
                "inc_allowance" to listOf("生活费", "零花钱", "家用"),
                "inc_salary" to listOf("工资", "薪资", "发薪"),
                "inc_bonus" to listOf("奖金", "绩效", "年终"),
                "inc_invest" to listOf("理财", "基金", "分红", "收益", "利息"),
                "inc_reimburse" to listOf("报销", "退款", "退货"),
                "inc_gift" to listOf("红包", "礼金", "转账")
            )
        }

        for ((id, kws) in rules) {
            if (kws.any { combined.contains(it) } && typed.any { it.id == id }) return id
        }
        val fallback = if (type == TransactionType.EXPENSE) "exp_other" else "inc_other"
        return typed.firstOrNull { it.id == fallback }?.id ?: typed.firstOrNull()?.id ?: fallback
    }
}
