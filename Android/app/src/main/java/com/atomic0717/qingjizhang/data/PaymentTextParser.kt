package com.atomic0717.qingjizhang.data

object PaymentTextParser {
    private val ignoredKeywords = listOf(
        "单号", "订单号", "编号", "余额", "剩余", "可用", "优惠", "立减",
        "减免", "满减", "抵扣", "折扣", "原价", "积分", "尾号", "卡号",
        "电话", "热线", "客服", "红包抵", "金币", "预计", "返现", "省"
    )
    private val positiveKeywords = listOf(
        "实付", "付款金额", "支付金额", "应付", "合计", "总计", "金额", "消费", "支付成功", "付款成功"
    )
    private val amountRegex = Regex("""(?:[¥￥]|RMB|CNY)?\s*([+-]?\s*\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)""", RegexOption.IGNORE_CASE)

    fun parse(text: String, categories: List<Category>, accounts: List<AssetAccount>): ParsedDraft {
        val lines = text.lines().map { it.trim() }.filter { it.isNotEmpty() }
        if (lines.isEmpty()) {
            return ParsedDraft(null, TransactionType.EXPENSE, "exp_other", null, "", "", "剪贴板为空，请复制支付文字后再试")
        }

        val amountResult = extractBestAmount(lines)
        val type = detectType(text, amountResult?.lineText)
        val merchant = extractMerchant(lines, amountResult?.lineIndex)
        val catId = matchCategory(merchant, text, type, categories)
        val accId = matchAccount(text, accounts)

        val summary = if (amountResult != null) {
            "已从文字识别 ${Formatters.currency(amountResult.value)}，请核对后保存"
        } else {
            "未定位到金额，已提取商户信息供核对"
        }

        return ParsedDraft(
            amount = amountResult?.value,
            type = type,
            categoryId = catId,
            accountId = accId,
            note = merchant,
            rawText = lines.joinToString("\n"),
            summary = summary
        )
    }

    private data class AmountHit(val value: Double, val lineIndex: Int, val lineText: String, val score: Double)

    private fun extractBestAmount(lines: List<String>): AmountHit? {
        var best: AmountHit? = null
        lines.forEachIndexed { idx, line ->
            if (line.contains(":") && !line.contains("¥") && !line.contains("￥") && !line.contains("金额") && !line.contains("实付")) return@forEachIndexed
            if (line.contains("年") && line.contains("月") && line.contains("日")) return@forEachIndexed
            if (ignoredKeywords.any { line.contains(it) }) return@forEachIndexed

            for (m in amountRegex.findAll(line)) {
                val full = m.value
                val rawNum = m.groupValues[1].replace(",", "").replace(" ", "").replace("+", "").replace("-", "")
                val value = rawNum.toDoubleOrNull() ?: continue
                if (value < 0.01 || value > 999999.99 || rawNum.length > 10) continue

                val hasCurrency = full.contains("¥") || full.contains("￥") || full.uppercase().contains("RMB") || line.contains("元")
                val hasDec = rawNum.contains(".")
                if (!hasCurrency && !hasDec) continue
                if (line.contains("%") && !hasCurrency) continue

                var score = 0.0
                if (hasCurrency) score += 45.0
                if (hasDec) score += if (rawNum.substringAfter(".").length == 2) 22.0 else 10.0
                if (positiveKeywords.any { line.contains(it) }) score += 32.0

                val stripped = line.replace(Regex("[¥￥元+,\\-\\s]"), "")
                if (stripped.toDoubleOrNull() != null) score += 30.0
                if (idx <= 6) score += (7 - idx) * 2.5

                val prev = lines.getOrNull(idx - 1).orEmpty()
                val next = lines.getOrNull(idx + 1).orEmpty()
                if (prev.contains("支付成功") || prev.contains("付款成功") || next.contains("支付成功")) score += 18.0

                if (best == null || score > best!!.score) {
                    best = AmountHit(roundMoney(value), idx, line, score)
                }
            }
        }
        return best
    }

    private fun detectType(fullText: String, amountLine: String?): TransactionType {
        val incWords = listOf("收款成功", "已存入零钱", "已存入余额", "收到转账", "收款金额", "退款成功", "已退款", "工资到账")
        val expWords = listOf("支付成功", "付款成功", "实付", "消费", "已支付")
        if (incWords.any { fullText.contains(it) } && expWords.none { fullText.contains(it) }) return TransactionType.INCOME
        if (amountLine?.trim()?.startsWith("+") == true) return TransactionType.INCOME
        return TransactionType.EXPENSE
    }

    private fun extractMerchant(lines: List<String>, amtIdx: Int?): String {
        val prefixes = listOf("收款方", "商户全称", "商户名称", "商户", "商家", "付款给", "交易对象", "商品说明", "商品")
        lines.forEachIndexed { idx, line ->
            for (p in prefixes) {
                if (line.startsWith(p)) {
                    var rem = line.removePrefix(p).trim(' ', ':', '：', '·', '-')
                    if (rem.isEmpty() && idx + 1 < lines.size) rem = lines[idx + 1].trim()
                    if (rem.isNotEmpty()) return rem.take(22)
                }
            }
        }

        val boilerplate = listOf(
            "支付成功", "付款成功", "收款成功", "已优惠", "立减", "银行", "零钱", "余额宝",
            "花呗", "信用卡", "单号", "支付时间", "支付方式", "查看", "完成", "微信支付", "支付宝", "积分", "优惠券", "客服"
        )
        fun valid(s: String): Boolean {
            val t = s.trim()
            if (t.length !in 2..24) return false
            if (boilerplate.any { t.contains(it) }) return false
            if (t.contains("¥") || t.contains("￥") || t.contains(":") || t.contains("%")) return false
            if (t.count { it.isDigit() } > t.length / 2) return false
            return true
        }

        if (amtIdx != null) {
            for (i in listOf(amtIdx - 1, amtIdx - 2, amtIdx + 1, amtIdx + 2)) {
                val cand = lines.getOrNull(i)
                if (cand != null && valid(cand)) return cand.take(22)
            }
        }
        return lines.firstOrNull { valid(it) }?.take(22).orEmpty()
    }

    private fun matchAccount(fullText: String, accounts: List<AssetAccount>): String? {
        val lower = fullText.lowercase()
        accounts.firstOrNull { it.name.length >= 2 && lower.contains(it.name.lowercase()) }?.let { return it.id }
        if (lower.contains("微信") || lower.contains("零钱")) {
            accounts.firstOrNull { it.name.contains("微信") }?.let { return it.id }
        }
        if (lower.contains("支付宝") || lower.contains("余额宝") || lower.contains("花呗")) {
            accounts.firstOrNull { it.name.contains("支付宝") }?.let { return it.id }
        }
        if (lower.contains("银行") || lower.contains("储蓄卡") || lower.contains("云闪付")) {
            accounts.firstOrNull { it.kind == AccountKind.BANK || it.name.contains("银行") }?.let { return it.id }
        }
        return null
    }

    private fun matchCategory(merchant: String, fullText: String, type: TransactionType, categories: List<Category>): String {
        val combined = "$merchant $fullText".lowercase()
        val typed = categories.filter { it.type == type }
        typed.firstOrNull { it.isCustom && it.name.isNotEmpty() && combined.contains(it.name.lowercase()) }?.let { return it.id }

        val rules = if (type == TransactionType.EXPENSE) {
            listOf(
                "exp_food" to listOf("餐", "饭", "面", "粉", "火锅", "烧烤", "奶茶", "咖啡", "瑞幸", "星巴克", "麦当劳", "肯德基", "霸王茶姬", "喜茶", "蜜雪", "美团外卖", "饿了么", "食堂", "小吃", "水果"),
                "exp_transport" to listOf("地铁", "公交", "滴滴", "打车", "出行", "高德", "哈啰", "单车", "12306", "高铁", "航空", "加油", "充电", "停车"),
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
