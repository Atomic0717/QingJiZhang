package com.atomic0717.qingjizhang.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.atomic0717.qingjizhang.data.*
import java.time.LocalDate
import java.time.YearMonth
import kotlin.math.abs

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LedgerScreen(
    repo: LedgerRepository,
    onOpenAdd: (LocalDate?) -> Unit,
    onEditTransaction: (Transaction) -> Unit,
    onOpenBudgetEditor: () -> Unit
) {
    var selectedMonth by remember { mutableStateOf(YearMonth.now()) }
    var isCalendarMode by remember { mutableStateOf(false) }
    var selectedDay by remember { mutableStateOf(LocalDate.now()) }
    var searchText by remember { mutableStateOf("") }

    val accent = MaterialTheme.colorScheme.primary
    val privacy = repo.privacyMode
    val isCurrentMonth = selectedMonth == YearMonth.now()

    val allMonthTx = remember(repo.transactions, selectedMonth) {
        repo.transactionsInMonth(selectedMonth)
    }
    val filteredTx = remember(repo.transactions, selectedMonth, searchText) {
        repo.transactionsInMonth(selectedMonth, searchText)
    }

    val monthExpense = remember(allMonthTx) { allMonthTx.filter { it.type == TransactionType.EXPENSE }.sumOf { it.amount } }
    val monthIncome = remember(allMonthTx) { allMonthTx.filter { it.type == TransactionType.INCOME }.sumOf { it.amount } }
    val monthBalance = monthIncome - monthExpense

    val dailyGroups = remember(filteredTx) {
        filteredTx.groupBy { Formatters.localDate(it.dateMillis) }
            .entries
            .sortedByDescending { it.key }
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            CenterAlignedTopAppBar(
                colors = TopAppBarDefaults.centerAlignedTopAppBarColors(
                    containerColor = MaterialTheme.colorScheme.background
                ),
                navigationIcon = { /* Top-left intentionally kept clean */ },
                title = {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        IconButton(onClick = {
                            selectedMonth = selectedMonth.minusMonths(1)
                            selectedDay = selectedMonth.atDay(1)
                        }) {
                            Icon(Icons.Rounded.ChevronLeft, contentDescription = "上月", tint = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Row(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(if (isCalendarMode) accent.copy(alpha = 0.14f) else Color.Transparent)
                                .clickable {
                                    isCalendarMode = !isCalendarMode
                                    if (isCalendarMode) {
                                        selectedDay = if (selectedMonth == YearMonth.now()) LocalDate.now() else selectedMonth.atDay(1)
                                    }
                                }
                                .padding(horizontal = 10.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Text(
                                text = "${selectedMonth.year}年${selectedMonth.monthValue}月",
                                fontSize = 17.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                            Icon(
                                imageVector = if (isCalendarMode) Icons.Rounded.FormatListBulleted else Icons.Rounded.CalendarMonth,
                                contentDescription = "切换日历",
                                tint = if (isCalendarMode) accent else MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.size(16.dp)
                            )
                        }
                        IconButton(onClick = {
                            selectedMonth = selectedMonth.plusMonths(1)
                            selectedDay = if (selectedMonth == YearMonth.now()) LocalDate.now() else selectedMonth.atDay(1)
                        }) {
                            Icon(Icons.Rounded.ChevronRight, contentDescription = "下月", tint = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                },
                actions = {
                    if (!isCurrentMonth) {
                        TextButton(onClick = {
                            selectedMonth = YearMonth.now()
                            selectedDay = LocalDate.now()
                        }) {
                            Text("本月", fontSize = 13.sp)
                        }
                    }
                    IconButton(onClick = { repo.togglePrivacyMode() }) {
                        Icon(
                            imageVector = if (privacy) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                            contentDescription = "隐私开关",
                            tint = accent
                        )
                    }
                }
            )
        },
        floatingActionButton = {
            FloatingActionButton(
                onClick = { onOpenAdd(if (isCalendarMode) selectedDay else null) },
                containerColor = accent,
                contentColor = Color.White,
                shape = CircleShape
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "记一笔", modifier = Modifier.size(28.dp))
            }
        }
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            contentPadding = PaddingValues(bottom = 88.dp)
        ) {
            // Auto recurring notice
            repo.autoGeneratedNotice?.let { notice ->
                item {
                    Surface(
                        shape = RoundedCornerShape(14.dp),
                        color = MaterialTheme.colorScheme.surface
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 14.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.Autorenew, contentDescription = null, tint = accent, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(8.dp))
                            Text(notice, fontSize = 13.sp, modifier = Modifier.weight(1f))
                            Icon(
                                Icons.Rounded.Close,
                                contentDescription = "关闭",
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.size(16.dp).clickable { repo.autoGeneratedNotice = null }
                            )
                        }
                    }
                }
            }

            // Search bar (List mode)
            if (!isCalendarMode) {
                item {
                    OutlinedTextField(
                        value = searchText,
                        onValueChange = { searchText = it },
                        placeholder = { Text("搜索备注、分类或账户", fontSize = 13.sp) },
                        leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp)) },
                        trailingIcon = {
                            if (searchText.isNotEmpty()) {
                                IconButton(onClick = { searchText = "" }) {
                                    Icon(Icons.Rounded.Close, contentDescription = "清空", modifier = Modifier.size(16.dp))
                                }
                            }
                        },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(14.dp)
                    )
                }
            }

            // Summary Card (Zero clutter when budget == 0)
            item {
                Surface(
                    shape = RoundedCornerShape(18.dp),
                    color = MaterialTheme.colorScheme.surface
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(14.dp)
                    ) {
                        Column {
                            Text("本月支出", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Spacer(Modifier.height(2.dp))
                            Text(
                                text = Formatters.maskedCurrency(monthExpense, privacy),
                                fontSize = 30.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(28.dp)) {
                            Column {
                                Text("本月收入", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(
                                    text = Formatters.maskedCurrency(monthIncome, privacy),
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = PositiveGreen
                                )
                            }
                            Column {
                                Text("本月结余", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(
                                    text = Formatters.maskedCurrency(monthBalance, privacy),
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = if (monthBalance >= 0) MaterialTheme.colorScheme.onSurface else DangerRed
                                )
                            }
                        }

                        if (repo.monthlyBudget > 0) {
                            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                            val ratio = (monthExpense / repo.monthlyBudget).toFloat()
                            val clamped = ratio.coerceIn(0f, 1f)
                            val isOver = ratio > 1f
                            val isWarn = ratio >= 0.8f && !isOver
                            val barColor = when {
                                isOver -> DangerRed
                                isWarn -> WarnOrange
                                else -> accent
                            }
                            val rem = repo.monthlyBudget - monthExpense

                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable { onOpenBudgetEditor() },
                                verticalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        text = "月度预算 ${Formatters.maskedCurrency(repo.monthlyBudget, privacy)}",
                                        fontSize = 12.sp,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                    Text(
                                        text = if (isOver) "超支 ${Formatters.maskedCurrency(abs(rem), privacy)}"
                                        else "剩余 ${Formatters.maskedCurrency(rem, privacy)}",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (isOver) DangerRed else MaterialTheme.colorScheme.onSurface
                                    )
                                }
                                LinearProgressIndicator(
                                    progress = { clamped },
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(7.dp)
                                        .clip(CircleShape),
                                    color = barColor,
                                    trackColor = MaterialTheme.colorScheme.surfaceVariant
                                )
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Text("已使用 ${(ratio * 100).toInt()}%", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    val daily = repo.remainingDailyBudget(selectedMonth, monthExpense)
                                    if (daily != null && !isOver) {
                                        Text(
                                            "日均可用 ${Formatters.maskedCurrency(daily, privacy)}",
                                            fontSize = 11.sp,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if (isCalendarMode) {
                item {
                    CalendarHeatmapCard(
                        month = selectedMonth,
                        transactions = allMonthTx,
                        selectedDay = selectedDay,
                        privacy = privacy,
                        accent = accent,
                        onSelectDay = { selectedDay = it }
                    )
                }

                val dayItems = allMonthTx.filter { Formatters.localDate(it.dateMillis) == selectedDay }
                item {
                    Text(
                        text = Formatters.dayHeader(selectedDay),
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = 4.dp)
                    )
                }
                if (dayItems.isEmpty()) {
                    item {
                        Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 14.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("当天暂无收支记录", fontSize = 14.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                TextButton(onClick = { onOpenAdd(selectedDay) }) {
                                    Text("补记一笔")
                                }
                            }
                        }
                    }
                } else {
                    item {
                        Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                            Column {
                                dayItems.forEachIndexed { idx, tx ->
                                    TransactionRowItem(repo, tx, privacy, onClick = { onEditTransaction(tx) })
                                    if (idx < dayItems.lastIndex) {
                                        HorizontalDivider(
                                            modifier = Modifier.padding(start = 64.dp),
                                            color = MaterialTheme.colorScheme.outlineVariant
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                if (dailyGroups.isEmpty()) {
                    item {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 48.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Icon(
                                imageVector = if (searchText.isEmpty()) Icons.Rounded.Inbox else Icons.Rounded.SearchOff,
                                contentDescription = null,
                                tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
                                modifier = Modifier.size(44.dp)
                            )
                            Spacer(Modifier.height(8.dp))
                            Text(
                                text = if (searchText.isEmpty()) "本月暂无账单" else "未找到匹配记录",
                                fontWeight = FontWeight.SemiBold,
                                fontSize = 15.sp
                            )
                            Spacer(Modifier.height(4.dp))
                            Text(
                                text = if (searchText.isEmpty()) "点击右下角「+」开始记录第一笔收支" else "试试更换搜索关键词",
                                fontSize = 13.sp,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                } else {
                    items(dailyGroups, key = { it.key.toString() }) { (day, items) ->
                        val dayExp = items.filter { it.type == TransactionType.EXPENSE }.sumOf { it.amount }
                        val dayInc = items.filter { it.type == TransactionType.INCOME }.sumOf { it.amount }
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 4.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(Formatters.dayHeader(day), fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                    if (dayInc > 0) Text("收 ${Formatters.maskedCurrency(dayInc, privacy)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    if (dayExp > 0) Text("支 ${Formatters.maskedCurrency(dayExp, privacy)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                            Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                                Column {
                                    items.forEachIndexed { idx, tx ->
                                        TransactionRowItem(repo, tx, privacy, onClick = { onEditTransaction(tx) })
                                        if (idx < items.lastIndex) {
                                            HorizontalDivider(
                                                modifier = Modifier.padding(start = 64.dp),
                                                color = MaterialTheme.colorScheme.outlineVariant
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun TransactionRowItem(
    repo: LedgerRepository,
    tx: Transaction,
    privacy: Boolean,
    onClick: () -> Unit
) {
    val cat = repo.categoryFor(tx.categoryId, tx.type)
    val accName = repo.accountFor(tx.accountId)?.name
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .background(cat.color.copy(alpha = 0.14f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = iconVectorFor(cat.icon),
                contentDescription = null,
                tint = cat.color,
                modifier = Modifier.size(19.dp)
            )
        }
        Spacer(Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(cat.name, fontSize = 15.sp, fontWeight = FontWeight.Medium)
            val subtitle = buildString {
                append(Formatters.time(tx.dateMillis))
                if (accName != null) append(" · $accName")
                if (tx.note.isNotEmpty()) append(" · ${tx.note}")
            }
            Text(
                text = subtitle,
                fontSize = 12.sp,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Spacer(Modifier.width(8.dp))
        Text(
            text = Formatters.maskedSignedCurrency(tx.amount, tx.type, privacy),
            fontSize = 15.sp,
            fontWeight = FontWeight.SemiBold,
            color = if (tx.type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
        )
    }
}

@Composable
private fun CalendarHeatmapCard(
    month: YearMonth,
    transactions: List<Transaction>,
    selectedDay: LocalDate,
    privacy: Boolean,
    accent: Color,
    onSelectDay: (LocalDate) -> Unit
) {
    val today = LocalDate.now()
    val firstDay = month.atDay(1)
    val leadingBlanks = firstDay.dayOfWeek.value % 7 // Sun=0..Sat=6
    val dayTotals = remember(transactions) {
        val map = mutableMapOf<Int, Pair<Double, Double>>()
        for (tx in transactions) {
            val d = Formatters.localDate(tx.dateMillis).dayOfMonth
            val cur = map[d] ?: (0.0 to 0.0)
            map[d] = if (tx.type == TransactionType.EXPENSE) (cur.first + tx.amount) to cur.second else cur.first to (cur.second + tx.amount)
        }
        map
    }
    val maxExp = (dayTotals.values.maxOfOrNull { it.first } ?: 0.0).coerceAtLeast(1.0)
    val cells = List(leadingBlanks) { null } + (1..month.lengthOfMonth()).map { it }

    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("月度收支日历", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Text("点选日期查明细", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Row(modifier = Modifier.fillMaxWidth()) {
                listOf("日", "一", "二", "三", "四", "五", "六").forEach { w ->
                    Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.Center) {
                        Text(w, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
            cells.chunked(7).forEach { week ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    week.forEach { day ->
                        if (day == null) {
                            Spacer(Modifier.weight(1f).height(44.dp))
                        } else {
                            val date = month.atDay(day)
                            val isSel = date == selectedDay
                            val isToday = date == today
                            val isFuture = date.isAfter(today)
                            val pair = dayTotals[day] ?: (0.0 to 0.0)
                            val intensity = if (pair.first > 0) (pair.first / maxExp).coerceIn(0.18, 1.0).toFloat() else 0f
                            val bg = when {
                                isSel -> accent
                                intensity > 0f -> accent.copy(alpha = 0.08f + intensity * 0.24f)
                                else -> MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.55f)
                            }
                            Column(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(44.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(bg)
                                    .then(
                                        if (isToday && !isSel) Modifier.border(1.2.dp, accent.copy(alpha = 0.7f), RoundedCornerShape(10.dp))
                                        else Modifier
                                    )
                                    .clickable { onSelectDay(date) },
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.Center
                            ) {
                                Text(
                                    text = "$day",
                                    fontSize = 12.sp,
                                    fontWeight = if (isSel || isToday) FontWeight.Bold else FontWeight.Medium,
                                    color = when {
                                        isSel -> Color.White
                                        isToday -> accent
                                        isFuture -> MaterialTheme.colorScheme.onSurfaceVariant
                                        else -> MaterialTheme.colorScheme.onSurface
                                    }
                                )
                                when {
                                    pair.first > 0 -> Text(
                                        text = if (privacy) "***" else "-${Formatters.compactNumber(pair.first)}",
                                        fontSize = 9.sp,
                                        maxLines = 1,
                                        color = if (isSel) Color.White.copy(alpha = 0.9f) else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.8f)
                                    )
                                    pair.second > 0 -> Text(
                                        text = if (privacy) "***" else "+${Formatters.compactNumber(pair.second)}",
                                        fontSize = 9.sp,
                                        maxLines = 1,
                                        color = if (isSel) Color.White else PositiveGreen
                                    )
                                    !isFuture -> Box(
                                        modifier = Modifier
                                            .padding(top = 2.dp)
                                            .size(4.dp)
                                            .clip(CircleShape)
                                            .background(if (isSel) Color.White.copy(alpha = 0.75f) else PositiveGreen.copy(alpha = 0.6f))
                                    )
                                }
                            }
                        }
                    }
                    repeat(7 - week.size) {
                        Spacer(Modifier.weight(1f).height(44.dp))
                    }
                }
            }
        }
    }
}
