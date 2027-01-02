package com.atomic0717.qingjizhang.data

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import java.text.DecimalFormat
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import java.util.UUID
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.roundToLong

enum class TransactionType(val raw: String, val title: String, val sign: String) {
    EXPENSE("expense", "支出", "-"),
    INCOME("income", "收入", "+");

    companion object {
        fun fromRaw(raw: String?): TransactionType =
            if (raw == "income") INCOME else EXPENSE
    }
}

enum class AccountKind(val raw: String, val title: String, val defaultIcon: String) {
    EWALLET("ewallet", "电子钱包", "yensign.circle.fill"),
    BANK("bank", "银行储蓄", "creditcard.fill"),
    INVESTMENT("investment", "理财投资", "chart.line.uptrend.xyaxis"),
    CREDIT("credit", "信用/负债", "banknote.fill");

    companion object {
        fun fromRaw(raw: String?): AccountKind =
            entries.firstOrNull { it.raw == raw } ?: BANK
    }
}

enum class RecurringFrequency(val raw: String, val title: String) {
    MONTHLY("monthly", "每月"),
    WEEKLY("weekly", "每周");

    companion object {
        fun fromRaw(raw: String?): RecurringFrequency =
            if (raw == "weekly") WEEKLY else MONTHLY
    }
}

enum class AppearanceMode(val raw: String, val title: String) {
    SYSTEM("system", "跟随系统"),
    LIGHT("light", "浅色"),
    DARK("dark", "深色");

    companion object {
        fun fromRaw(raw: String?): AppearanceMode =
            entries.firstOrNull { it.raw == raw } ?: SYSTEM
    }
}

enum class ThemeStyle(val raw: String, val title: String, val subtitle: String) {
    IMMERSIVE("immersive", "沉浸换肤", "渐变总览卡 · 按钮与柔和页底全站联动"),
    CLASSIC("classic", "经典纯色", "v1.4.0 极简纯白/深灰底色 · 强调色点缀");

    companion object {
        fun fromRaw(raw: String?): ThemeStyle =
            entries.firstOrNull { it.raw == raw } ?: IMMERSIVE
    }
}

enum class ThemeColorOption(
    val raw: String,
    val title: String,
    val lightHex: String,
    val darkHex: String,
    val buttonLightHex: String,
    val buttonDarkHex: String,
    val heroLightStartHex: String,
    val heroLightEndHex: String,
    val heroDarkStartHex: String,
    val heroDarkEndHex: String,
    val pageLightBgHex: String,
    val pageDarkBgHex: String,
    val swatchHex: String
) {
    BLUE("blue", "经典蓝", "2563EB", "60A5FA", "2563EB", "2563EB", "2563EB", "1E40AF", "1D4ED8", "172554", "EEF3FC", "090D16", "2563EB"),
    TEAL("teal", "松石绿", "0D9488", "2DD4BF", "0D9488", "0F766E", "0D9488", "115E59", "0F766E", "042F2E", "ECF7F6", "071212", "0D9488"),
    GREEN("green", "森林绿", "16A34A", "4ADE80", "16A34A", "15803D", "16A34A", "166534", "15803D", "052E16", "EDF7F0", "08120B", "16A34A"),
    AMBER("amber", "暖琥珀", "D97706", "FBBF24", "D97706", "B45309", "D97706", "B45309", "B45309", "78350F", "FAF4EB", "130E08", "D97706"),
    YELLOW("yellow", "阳光黄", "CA8A04", "FACC15", "FACC15", "EAB308", "FDE047", "FACC15", "FACC15", "CA8A04", "FEFCE8", "141208", "FACC15"),
    ROSE("rose", "珊瑚红", "E11D48", "FB7185", "E11D48", "BE123C", "E11D48", "9F1239", "BE123C", "4C0519", "FBF0F2", "14090D", "E11D48"),
    SLATE("slate", "极简墨", "334155", "94A3B8", "334155", "475569", "334155", "1E293B", "334155", "0F172A", "EFF1F5", "0B0D11", "334155");

    val usesDarkForeground: Boolean get() = this == YELLOW
    val onButtonColor: Color get() = if (usesDarkForeground) Color(0xFF1C1917) else Color.White

    fun color(dark: Boolean): Color = parseHexColor(if (dark) darkHex else lightHex)
    fun buttonColor(dark: Boolean): Color = parseHexColor(if (dark) buttonDarkHex else buttonLightHex)
    fun heroColors(dark: Boolean): List<Color> = if (dark) {
        listOf(parseHexColor(heroDarkStartHex), parseHexColor(heroDarkEndHex))
    } else {
        listOf(parseHexColor(heroLightStartHex), parseHexColor(heroLightEndHex))
    }
    fun pageBackground(dark: Boolean): Color = parseHexColor(if (dark) pageDarkBgHex else pageLightBgHex)
    val swatchColor: Color get() = parseHexColor(swatchHex)

    companion object {
        val classicColors: List<ThemeColorOption> = listOf(BLUE, GREEN, YELLOW, SLATE)

        fun fromRaw(raw: String?): ThemeColorOption =
            entries.firstOrNull { it.raw == raw } ?: BLUE

        fun resolved(option: ThemeColorOption, style: ThemeStyle): ThemeColorOption =
            if (style == ThemeStyle.CLASSIC && option !in classicColors) BLUE else option
    }
}

enum class BackupReminderInterval(val days: Int, val title: String) {
    OFF(0, "关闭"),
    WEEKLY(7, "每 7 天"),
    BIWEEKLY(14, "每 14 天"),
    MONTHLY(30, "每 30 天");

    companion object {
        fun fromDays(days: Int): BackupReminderInterval =
            entries.firstOrNull { it.days == days } ?: BIWEEKLY
    }
}

data class AssetAccount(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val kind: AccountKind = AccountKind.BANK,
    val icon: String = "creditcard.fill",
    val colorHex: String = "2563EB",
    val balance: Double = 0.0,
    val includeInTotal: Boolean = true
) {
    val color: Color get() = parseHexColor(colorHex)

    companion object {
        val defaultAccounts: List<AssetAccount> = listOf(
            AssetAccount(id = "acc_wechat", name = "微信", kind = AccountKind.EWALLET, icon = "message.fill", colorHex = "10B981", balance = 0.0),
            AssetAccount(id = "acc_alipay", name = "支付宝", kind = AccountKind.EWALLET, icon = "yensign.circle.fill", colorHex = "2563EB", balance = 0.0),
            AssetAccount(id = "acc_bank", name = "银行卡", kind = AccountKind.BANK, icon = "creditcard.fill", colorHex = "6366F1", balance = 0.0)
        )

        val selectableIcons: List<String> = listOf(
            "message.fill", "yensign.circle.fill", "creditcard.fill", "building.columns.fill",
            "wallet.pass.fill", "banknote.fill", "chart.line.uptrend.xyaxis", "dollarsign.circle.fill",
            "iphone", "qrcode", "bag.fill", "briefcase.fill",
            "lock.shield.fill", "star.fill", "giftcard.fill", "tray.full.fill"
        )
    }
}

data class AccountTransfer(
    val id: String = UUID.randomUUID().toString(),
    val fromAccountId: String,
    val toAccountId: String,
    val amount: Double,
    val note: String = "",
    val dateMillis: Long = System.currentTimeMillis()
)

data class Category(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val icon: String,
    val colorHex: String,
    val type: TransactionType,
    val isCustom: Boolean = false,
    val isHidden: Boolean = false,
    val monthlyBudget: Double = 0.0
) {
    val color: Color get() = parseHexColor(colorHex)

    companion object {
        val allowanceIncomeCategory = Category(
            id = "inc_allowance",
            name = "生活费",
            icon = "wallet.pass.fill",
            colorHex = "14B8A6",
            type = TransactionType.INCOME
        )

        val defaultExpenseCategories: List<Category> = listOf(
            Category(id = "exp_food", name = "餐饮", icon = "fork.knife", colorHex = "F97316", type = TransactionType.EXPENSE),
            Category(id = "exp_transport", name = "交通", icon = "tram.fill", colorHex = "3B82F6", type = TransactionType.EXPENSE),
            Category(id = "exp_shopping", name = "购物", icon = "bag.fill", colorHex = "EC4899", type = TransactionType.EXPENSE),
            Category(id = "exp_daily", name = "日用", icon = "basket.fill", colorHex = "14B8A6", type = TransactionType.EXPENSE),
            Category(id = "exp_home", name = "居家", icon = "house.fill", colorHex = "6366F1", type = TransactionType.EXPENSE),
            Category(id = "exp_fun", name = "娱乐", icon = "gamecontroller.fill", colorHex = "A855F7", type = TransactionType.EXPENSE),
            Category(id = "exp_health", name = "医疗", icon = "cross.case.fill", colorHex = "EF4444", type = TransactionType.EXPENSE),
            Category(id = "exp_study", name = "学习", icon = "book.fill", colorHex = "0EA5E9", type = TransactionType.EXPENSE),
            Category(id = "exp_clothes", name = "服饰", icon = "tshirt.fill", colorHex = "F43F5E", type = TransactionType.EXPENSE),
            Category(id = "exp_social", name = "人情", icon = "gift.fill", colorHex = "EAB308", type = TransactionType.EXPENSE),
            Category(id = "exp_telecom", name = "通讯", icon = "phone.fill", colorHex = "10B981", type = TransactionType.EXPENSE),
            Category(id = "exp_other", name = "其他", icon = "ellipsis.circle.fill", colorHex = "64748B", type = TransactionType.EXPENSE)
        )

        val defaultIncomeCategories: List<Category> = listOf(
            Category(id = "inc_salary", name = "工资", icon = "banknote.fill", colorHex = "10B981", type = TransactionType.INCOME),
            allowanceIncomeCategory,
            Category(id = "inc_bonus", name = "奖金", icon = "sparkles", colorHex = "F59E0B", type = TransactionType.INCOME),
            Category(id = "inc_invest", name = "理财", icon = "chart.line.uptrend.xyaxis", colorHex = "3B82F6", type = TransactionType.INCOME),
            Category(id = "inc_parttime", name = "兼职", icon = "briefcase.fill", colorHex = "8B5CF6", type = TransactionType.INCOME),
            Category(id = "inc_reimburse", name = "报销", icon = "doc.text.fill", colorHex = "06B6D4", type = TransactionType.INCOME),
            Category(id = "inc_gift", name = "礼金", icon = "envelope.fill", colorHex = "EC4899", type = TransactionType.INCOME),
            Category(id = "inc_other", name = "其他", icon = "plus.circle.fill", colorHex = "64748B", type = TransactionType.INCOME)
        )

        val allDefaults: List<Category> = defaultExpenseCategories + defaultIncomeCategories

        val selectableIcons: List<String> = listOf(
            "fork.knife", "cup.and.saucer.fill", "tram.fill", "car.fill",
            "bag.fill", "cart.fill", "basket.fill", "house.fill",
            "bolt.fill", "wifi", "gamecontroller.fill", "film.fill",
            "music.note", "cross.case.fill", "pills.fill", "book.fill",
            "graduationcap.fill", "tshirt.fill", "gift.fill", "pawprint.fill",
            "airplane", "dumbbell.fill", "phone.fill", "creditcard.fill",
            "wallet.pass.fill", "banknote.fill", "sparkles", "chart.line.uptrend.xyaxis",
            "briefcase.fill", "doc.text.fill", "envelope.fill", "star.fill"
        )

        val selectableColors: List<String> = listOf(
            "2563EB", "0EA5E9", "14B8A6", "10B981",
            "84CC16", "EAB308", "F97316", "EF4444",
            "F43F5E", "EC4899", "A855F7", "6366F1",
            "64748B"
        )
    }
}

data class Transaction(
    val id: String = UUID.randomUUID().toString(),
    val amount: Double,
    val type: TransactionType,
    val categoryId: String,
    val accountId: String? = null,
    val note: String = "",
    val dateMillis: Long = System.currentTimeMillis(),
    val refundedAmount: Double = 0.0,
    val refundAccountId: String? = null,
    val tags: List<String> = emptyList(),
    val receiptImageName: String? = null,
    val externalOrderId: String? = null
) {
    val effectiveRefunded: Double
        get() = if (type == TransactionType.EXPENSE) refundedAmount.coerceIn(0.0, amount) else 0.0

    val netAmount: Double
        get() = roundMoney((amount - effectiveRefunded).coerceAtLeast(0.0))

    val hasRefund: Boolean
        get() = effectiveRefunded > 0.001

    val isFullyRefunded: Boolean
        get() = type == TransactionType.EXPENSE && effectiveRefunded >= amount - 0.001 && amount > 0.0

    companion object {
        fun normalizeTags(raw: List<String>): List<String> {
            val seen = LinkedHashSet<String>()
            for (item in raw) {
                var clean = item.trim()
                while (clean.startsWith("#")) clean = clean.removePrefix("#").trim()
                if (clean.length > 16) clean = clean.take(16)
                if (clean.isNotEmpty()) seen.add(clean)
            }
            return seen.toList()
        }
    }
}

data class TagStat(
    val tag: String,
    val expense: Double,
    val income: Double,
    val count: Int
)

data class RecurringRule(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val amount: Double,
    val type: TransactionType,
    val categoryId: String,
    val accountId: String? = null,
    val frequency: RecurringFrequency = RecurringFrequency.MONTHLY,
    val dayOfPeriod: Int = 1,
    val isEnabled: Boolean = true,
    val createdAtMillis: Long = System.currentTimeMillis(),
    val lastGeneratedMillis: Long? = null
) {
    val scheduleDescription: String
        get() = when (frequency) {
            RecurringFrequency.MONTHLY -> "每月 $dayOfPeriod 日"
            RecurringFrequency.WEEKLY -> "每${Formatters.weekdayName(dayOfPeriod)}"
        }
}

data class ParsedDraft(
    val amount: Double?,
    val type: TransactionType,
    val categoryId: String,
    val accountId: String?,
    val note: String,
    val candidateNotes: List<String> = emptyList(),
    val rawText: String,
    val summary: String
)

fun parseHexColor(hex: String): Color {
    val clean = hex.trim().removePrefix("#")
    return try {
        val value = clean.toLong(16)
        val r = ((value shr 16) and 0xFF).toInt()
        val g = ((value shr 8) and 0xFF).toInt()
        val b = (value and 0xFF).toInt()
        Color(r, g, b)
    } catch (_: Exception) {
        Color(0xFF64748B)
    }
}

fun roundMoney(v: Double): Double = (v * 100.0).roundToLong() / 100.0

fun iconVectorFor(name: String): ImageVector = when (name) {
    "fork.knife" -> Icons.Rounded.Restaurant
    "cup.and.saucer.fill" -> Icons.Rounded.LocalCafe
    "tram.fill" -> Icons.Rounded.DirectionsTransit
    "car.fill" -> Icons.Rounded.DirectionsCar
    "bag.fill" -> Icons.Rounded.ShoppingBag
    "cart.fill" -> Icons.Rounded.ShoppingCart
    "basket.fill" -> Icons.Rounded.ShoppingBasket
    "house.fill" -> Icons.Rounded.Home
    "bolt.fill" -> Icons.Rounded.Bolt
    "wifi" -> Icons.Rounded.Wifi
    "gamecontroller.fill" -> Icons.Rounded.SportsEsports
    "film.fill" -> Icons.Rounded.Movie
    "music.note" -> Icons.Rounded.MusicNote
    "cross.case.fill" -> Icons.Rounded.MedicalServices
    "pills.fill" -> Icons.Rounded.Medication
    "book.fill" -> Icons.Rounded.MenuBook
    "graduationcap.fill" -> Icons.Rounded.School
    "tshirt.fill" -> Icons.Rounded.Checkroom
    "gift.fill" -> Icons.Rounded.CardGiftcard
    "pawprint.fill" -> Icons.Rounded.Pets
    "airplane" -> Icons.Rounded.Flight
    "dumbbell.fill" -> Icons.Rounded.FitnessCenter
    "phone.fill" -> Icons.Rounded.PhoneIphone
    "creditcard.fill" -> Icons.Rounded.CreditCard
    "wallet.pass.fill" -> Icons.Rounded.AccountBalanceWallet
    "banknote.fill" -> Icons.Rounded.Payments
    "sparkles" -> Icons.Rounded.AutoAwesome
    "chart.line.uptrend.xyaxis" -> Icons.Rounded.TrendingUp
    "briefcase.fill" -> Icons.Rounded.Work
    "doc.text.fill" -> Icons.Rounded.ReceiptLong
    "envelope.fill" -> Icons.Rounded.Redeem
    "message.fill" -> Icons.Rounded.ChatBubble
    "yensign.circle.fill" -> Icons.Rounded.CurrencyYen
    "building.columns.fill" -> Icons.Rounded.AccountBalance
    "dollarsign.circle.fill" -> Icons.Rounded.MonetizationOn
    "iphone" -> Icons.Rounded.Smartphone
    "qrcode" -> Icons.Rounded.QrCode2
    "lock.shield.fill" -> Icons.Rounded.VerifiedUser
    "giftcard.fill" -> Icons.Rounded.CardMembership
    "tray.full.fill" -> Icons.Rounded.Inbox
    "star.fill" -> Icons.Rounded.Star
    "plus.circle.fill" -> Icons.Rounded.AddCircle
    else -> Icons.Rounded.MoreHoriz
}

object Formatters {
    private val moneyFmt = DecimalFormat("#,##0.00")
    private val plainFmt = DecimalFormat("0.##")
    private val zone: ZoneId get() = ZoneId.systemDefault()

    private val dayHeaderFmt = DateTimeFormatter.ofPattern("M月d日 EEEE", Locale.CHINA)
    private val shortDateFmt = DateTimeFormatter.ofPattern("M月d日", Locale.CHINA)
    private val fullDateFmt = DateTimeFormatter.ofPattern("yyyy年M月d日", Locale.CHINA)
    private val dateTimeFmt = DateTimeFormatter.ofPattern("M月d日 HH:mm", Locale.CHINA)
    private val timeFmt = DateTimeFormatter.ofPattern("HH:mm", Locale.CHINA)
    private val csvFmt = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss", Locale.US)
    private val fileDateFmt = DateTimeFormatter.ofPattern("yyyyMMdd", Locale.US)

    fun toIso8601(millis: Long): String =
        Instant.ofEpochMilli(millis).truncatedTo(ChronoUnit.SECONDS).toString()

    fun fromIso8601(raw: String?): Long? {
        if (raw.isNullOrBlank()) return null
        return try {
            Instant.parse(raw).toEpochMilli()
        } catch (_: Exception) {
            try {
                OffsetDateTime.parse(raw).toInstant().toEpochMilli()
            } catch (_: Exception) {
                null
            }
        }
    }

    fun currency(v: Double): String {
        val text = moneyFmt.format(abs(v))
        return if (v < 0) "-¥$text" else "¥$text"
    }

    fun maskedCurrency(v: Double, hidden: Boolean): String =
        if (hidden) "****" else currency(v)

    fun signedCurrency(v: Double, type: TransactionType): String =
        "${type.sign}¥${moneyFmt.format(abs(v))}"

    fun maskedSignedCurrency(v: Double, type: TransactionType, hidden: Boolean): String =
        if (hidden) "****" else signedCurrency(v, type)

    fun compactNumber(v: Double): String = when {
        v >= 10000 -> String.format(Locale.US, "%.1fw", v / 10000.0)
        v >= 1000 || v == floor(v) -> String.format(Locale.US, "%.0f", v)
        else -> String.format(Locale.US, "%.1f", v)
    }

    fun plainAmount(v: Double): String = plainFmt.format(v)

    fun localDate(millis: Long): LocalDate =
        Instant.ofEpochMilli(millis).atZone(zone).toLocalDate()

    fun dayHeader(date: LocalDate): String = date.format(dayHeaderFmt)
    fun shortDate(millis: Long): String = Instant.ofEpochMilli(millis).atZone(zone).format(shortDateFmt)
    fun fullDate(millis: Long): String = Instant.ofEpochMilli(millis).atZone(zone).format(fullDateFmt)
    fun dateTime(millis: Long): String = Instant.ofEpochMilli(millis).atZone(zone).format(dateTimeFmt)
    fun time(millis: Long): String = Instant.ofEpochMilli(millis).atZone(zone).format(timeFmt)
    fun csvDate(millis: Long): String = Instant.ofEpochMilli(millis).atZone(zone).format(csvFmt)
    fun fileDateTag(): String = Instant.now().atZone(zone).format(fileDateFmt)

    fun weekdayName(weekday: Int): String = when (weekday) {
        1 -> "周日"
        2 -> "周一"
        3 -> "周二"
        4 -> "周三"
        5 -> "周四"
        6 -> "周五"
        7 -> "周六"
        else -> "周一"
    }
}
