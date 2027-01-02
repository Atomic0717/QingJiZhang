package com.atomic0717.qingjizhang.ui

import android.graphics.Bitmap
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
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
import androidx.compose.ui.text.style.TextDecoration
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
    onDuplicateTransaction: (Transaction) -> Unit,
    onOpenBudgetEditor: () -> Unit
) {
    var selectedMonth by remember { mutableStateOf(YearMonth.now()) }
    var isCalendarMode by remember { mutableStateOf(false) }
    var selectedDay by remember { mutableStateOf(LocalDate.now()) }

    // Search & Global Multi-Filter
    var searchText by remember { mutableStateOf("") }
    var showFilterPanel by remember { mutableStateOf(false) }
    var searchAllTime by remember { mutableStateOf(false) }
    var filterType by remember { mutableStateOf<TransactionType?>(null) }
    var filterCategoryId by remember { mutableStateOf<String?>(null) }
    var filterAccountId by remember { mutableStateOf<String?>(null) }
    var filterTag by remember { mutableStateOf<String?>(null) }

    // Quick Action Menus / Dialogs
    var actionTargetTx by remember { mutableStateOf<Transaction?>(null) }
    var refundTargetTx by remember { mutableStateOf<Transaction?>(null) }
    var viewingReceiptBitmap by remember { mutableStateOf<Bitmap?>(null) }

    val qingTheme = LocalQingTheme.current
    val accent = qingTheme.accent
    val privacy = repo.privacyMode
    val isCurrentMonth = selectedMonth == YearMonth.now()

    val hasActiveFilter = searchText.isNotBlank()
        || searchAllTime
        || filterType != null
        || filterCategoryId != null
        || filterAccountId != null
        || filterTag != null

    val allMonthTx = remember(repo.transactions, selectedMonth) {
        repo.transactionsInMonth(selectedMonth)
    }
    val filteredTx = remember(repo.transactions, selectedMonth, searchText, searchAllTime, filterType, filterCategoryId, filterAccountId, filterTag) {
        repo.filteredTransactions(
            month = if (searchAllTime) null else selectedMonth,
            search = searchText,
            type = filterType,
            categoryId = filterCategoryId,
            accountId = filterAccountId,
            tag = filterTag
        )
    }

    val monthExpense = remember(allMonthTx) { allMonthTx.filter { it.type == TransactionType.EXPENSE }.sumOf { it.netAmount } }
    val monthIncome = remember(allMonthTx) { allMonthTx.filter { it.type == TransactionType.INCOME }.sumOf { it.netAmount } }
    val monthBalance = monthIncome - monthExpense

    val filteredExpense = remember(filteredTx) { filteredTx.filter { it.type == TransactionType.EXPENSE }.sumOf { it.netAmount } }
    val filteredIncome = remember(filteredTx) { filteredTx.filter { it.type == TransactionType.INCOME }.sumOf { it.netAmount } }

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
                    if (!isCurrentMonth && !searchAllTime) {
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
                containerColor = qingTheme.buttonColor,
                contentColor = qingTheme.onButtonColor,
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
            repo.autoGeneratedNotice?.let { notice ->
                item {
                    Surface(
                        shape = RoundedCornerShape(14.dp),
                        color = MaterialTheme.colorScheme.surface
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp),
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
                        placeholder = { Text("搜索备注、分类、账户或 #标签", fontSize = 13.sp) },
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

            // Summary Card (Immersive Gradient vs Classic Pure)
            item {
                if (qingTheme.isImmersive) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(18.dp))
                            .background(qingTheme.heroGradient)
                    ) {
                        Column(
                            modifier = Modifier.fillMaxWidth().padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            Column {
                                Text("本月支出", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = Formatters.maskedCurrency(monthExpense, privacy),
                                    fontSize = 30.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = qingTheme.heroPrimaryText
                                )
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.Bottom
                            ) {
                                Row(horizontalArrangement = Arrangement.spacedBy(24.dp), modifier = Modifier.weight(1f)) {
                                    Column {
                                        Text("本月收入", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                        Text(
                                            text = Formatters.maskedCurrency(monthIncome, privacy),
                                            fontSize = 15.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = qingTheme.heroPrimaryText
                                        )
                                    }
                                    Column {
                                        Text("本月结余", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                        Text(
                                            text = Formatters.maskedCurrency(monthBalance, privacy),
                                            fontSize = 15.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = if (monthBalance >= 0) qingTheme.heroPrimaryText else qingTheme.heroAlertText
                                        )
                                    }
                                }
                                if (!isCalendarMode) {
                                    val active = showFilterPanel || hasActiveFilter
                                    Row(
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .background(if (active) qingTheme.heroActiveSurface else qingTheme.heroSubtleSurface)
                                            .clickable { showFilterPanel = !showFilterPanel }
                                            .padding(horizontal = 10.dp, vertical = 5.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Icon(
                                            Icons.Rounded.FilterList,
                                            contentDescription = "筛选",
                                            tint = qingTheme.heroPrimaryText,
                                            modifier = Modifier.size(14.dp)
                                        )
                                        Text(
                                            if (hasActiveFilter) "筛选中" else "筛选",
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = qingTheme.heroPrimaryText
                                        )
                                    }
                                }
                            }

                            if (repo.monthlyBudget > 0) {
                                HorizontalDivider(color = qingTheme.heroDivider)
                                val ratio = (monthExpense / repo.monthlyBudget).toFloat()
                                val clamped = ratio.coerceIn(0f, 1f)
                                val isOver = ratio > 1f
                                val isWarn = ratio >= 0.8f && !isOver
                                val barColor = when {
                                    isOver -> qingTheme.heroOverBudgetColor
                                    isWarn -> qingTheme.heroAlertText
                                    else -> qingTheme.heroProgressFill
                                }
                                val rem = repo.monthlyBudget - monthExpense

                                Column(
                                    modifier = Modifier.fillMaxWidth().clickable { onOpenBudgetEditor() },
                                    verticalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text(
                                            "月度预算 ${Formatters.maskedCurrency(repo.monthlyBudget, privacy)}",
                                            fontSize = 12.sp,
                                            color = qingTheme.heroSecondaryText
                                        )
                                        Text(
                                            text = if (isOver) "超支 ${Formatters.maskedCurrency(abs(rem), privacy)}" else "剩余 ${Formatters.maskedCurrency(rem, privacy)}",
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = if (isOver) qingTheme.heroOverBudgetColor else qingTheme.heroPrimaryText
                                        )
                                    }
                                    LinearProgressIndicator(
                                        progress = { clamped },
                                        modifier = Modifier.fillMaxWidth().height(7.dp).clip(CircleShape),
                                        color = barColor,
                                        trackColor = qingTheme.heroProgressTrack
                                    )
                                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                        Text("已使用 ${(ratio * 100).toInt()}%", fontSize = 11.sp, color = qingTheme.heroSecondaryText)
                                        val daily = repo.remainingDailyBudget(selectedMonth, monthExpense)
                                        if (daily != null && !isOver) {
                                            Text("日均可用 ${Formatters.maskedCurrency(daily, privacy)}", fontSize = 11.sp, color = qingTheme.heroSecondaryText)
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = MaterialTheme.colorScheme.surface
                    ) {
                        Column(
                            modifier = Modifier.fillMaxWidth().padding(18.dp),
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
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.Bottom
                            ) {
                                Row(horizontalArrangement = Arrangement.spacedBy(24.dp), modifier = Modifier.weight(1f)) {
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
                                if (!isCalendarMode) {
                                    val active = showFilterPanel || hasActiveFilter
                                    Row(
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .background(if (active) accent.copy(alpha = 0.15f) else MaterialTheme.colorScheme.surfaceVariant)
                                            .clickable { showFilterPanel = !showFilterPanel }
                                            .padding(horizontal = 10.dp, vertical = 5.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Icon(
                                            Icons.Rounded.FilterList,
                                            contentDescription = "筛选",
                                            tint = if (active) accent else MaterialTheme.colorScheme.onSurfaceVariant,
                                            modifier = Modifier.size(14.dp)
                                        )
                                        Text(
                                            if (hasActiveFilter) "筛选中" else "筛选",
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = if (active) accent else MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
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
                                    modifier = Modifier.fillMaxWidth().clickable { onOpenBudgetEditor() },
                                    verticalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text("月度预算 ${Formatters.maskedCurrency(repo.monthlyBudget, privacy)}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        Text(
                                            text = if (isOver) "超支 ${Formatters.maskedCurrency(abs(rem), privacy)}" else "剩余 ${Formatters.maskedCurrency(rem, privacy)}",
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = if (isOver) DangerRed else MaterialTheme.colorScheme.onSurface
                                        )
                                    }
                                    LinearProgressIndicator(
                                        progress = { clamped },
                                        modifier = Modifier.fillMaxWidth().height(7.dp).clip(CircleShape),
                                        color = barColor,
                                        trackColor = MaterialTheme.colorScheme.surfaceVariant
                                    )
                                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                        Text("已使用 ${(ratio * 100).toInt()}%", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        val daily = repo.remainingDailyBudget(selectedMonth, monthExpense)
                                        if (daily != null && !isOver) {
                                            Text("日均可用 ${Formatters.maskedCurrency(daily, privacy)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Multi-filter & Live Totals Bar (animated expand/collapse)
            item(key = "filter_panel_slot") {
                AnimatedVisibility(
                    visible = !isCalendarMode && (showFilterPanel || hasActiveFilter),
                    enter = fadeIn(tween(220)) + expandVertically(tween(260)),
                    exit = fadeOut(tween(180)) + shrinkVertically(tween(220))
                ) {
                    FilterPanelCard(
                        repo = repo,
                        accent = accent,
                        privacy = privacy,
                        searchAllTime = searchAllTime,
                        onToggleAllTime = { searchAllTime = !searchAllTime },
                        filterType = filterType,
                        onTypeChange = {
                            filterType = it
                            if (filterCategoryId != null && it != null && repo.categories.firstOrNull { c -> c.id == filterCategoryId }?.type != it) {
                                filterCategoryId = null
                            }
                        },
                        filterCategoryId = filterCategoryId,
                        onCategoryChange = { filterCategoryId = it },
                        filterAccountId = filterAccountId,
                        onAccountChange = { filterAccountId = it },
                        filterTag = filterTag,
                        onTagChange = { filterTag = it },
                        hasActiveFilter = hasActiveFilter,
                        onReset = {
                            searchText = ""
                            searchAllTime = false
                            filterType = null
                            filterCategoryId = null
                            filterAccountId = null
                            filterTag = null
                        },
                        resultCount = filteredTx.size,
                        filteredExpense = filteredExpense,
                        filteredIncome = filteredIncome
                    )
                }
            }

            // Animated Calendar Heatmap Card
            item(key = "calendar_heatmap_slot") {
                AnimatedVisibility(
                    visible = isCalendarMode,
                    enter = fadeIn(tween(260)) + expandVertically(tween(300)) + scaleIn(initialScale = 0.96f, animationSpec = tween(280)),
                    exit = fadeOut(tween(180)) + shrinkVertically(tween(240))
                ) {
                    CalendarHeatmapCard(
                        month = selectedMonth,
                        transactions = allMonthTx,
                        selectedDay = selectedDay,
                        privacy = privacy,
                        accent = accent,
                        onSelectDay = { selectedDay = it }
                    )
                }
            }

            if (isCalendarMode) {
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
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 14.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("当天暂无收支记录", fontSize = 14.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                TextButton(onClick = { onOpenAdd(selectedDay) }) { Text("补记一笔") }
                            }
                        }
                    }
                } else {
                    item {
                        Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                            Column {
                                dayItems.forEachIndexed { idx, tx ->
                                    TransactionRowItem(
                                        repo = repo,
                                        tx = tx,
                                        privacy = privacy,
                                        onClick = { onEditTransaction(tx) },
                                        onLongClick = { actionTargetTx = tx }
                                    )
                                    if (idx < dayItems.lastIndex) {
                                        HorizontalDivider(modifier = Modifier.padding(start = 64.dp), color = MaterialTheme.colorScheme.outlineVariant)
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
                            modifier = Modifier.fillMaxWidth().padding(vertical = 48.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Icon(
                                imageVector = if (!hasActiveFilter) Icons.Rounded.Inbox else Icons.Rounded.SearchOff,
                                contentDescription = null,
                                tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
                                modifier = Modifier.size(44.dp)
                            )
                            Spacer(Modifier.height(8.dp))
                            Text(
                                text = if (!hasActiveFilter) "本月暂无账单" else "未找到匹配记录",
                                fontWeight = FontWeight.SemiBold,
                                fontSize = 15.sp
                            )
                            Spacer(Modifier.height(4.dp))
                            Text(
                                text = if (!hasActiveFilter) "点击右下角「+」开始记录第一笔收支" else "试试切换「全部时间」或更换筛选条件",
                                fontSize = 13.sp,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                } else {
                    items(dailyGroups, key = { it.key.toString() }) { (day, items) ->
                        val dayExp = items.filter { it.type == TransactionType.EXPENSE }.sumOf { it.netAmount }
                        val dayInc = items.filter { it.type == TransactionType.INCOME }.sumOf { it.netAmount }
                        val headerText = if (searchAllTime) "${day.year}年${day.monthValue}月${day.dayOfMonth}日" else Formatters.dayHeader(day)
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(headerText, fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                    if (dayInc > 0) Text("收 ${Formatters.maskedCurrency(dayInc, privacy)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    if (dayExp > 0) Text("支 ${Formatters.maskedCurrency(dayExp, privacy)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                            Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                                Column {
                                    items.forEachIndexed { idx, tx ->
                                        TransactionRowItem(
                                            repo = repo,
                                            tx = tx,
                                            privacy = privacy,
                                            onClick = { onEditTransaction(tx) },
                                            onLongClick = { actionTargetTx = tx }
                                        )
                                        if (idx < items.lastIndex) {
                                            HorizontalDivider(modifier = Modifier.padding(start = 64.dp), color = MaterialTheme.colorScheme.outlineVariant)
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

    // Long-press quick action menu
    actionTargetTx?.let { tx ->
        val cat = repo.categoryFor(tx.categoryId, tx.type)
        AlertDialog(
            onDismissRequest = { actionTargetTx = null },
            title = { Text("${cat.name} · ${Formatters.maskedSignedCurrency(tx.netAmount, tx.type, privacy)}", fontSize = 16.sp) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    TextButton(
                        onClick = {
                            actionTargetTx = null
                            onDuplicateTransaction(tx)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("再记一笔（复用内容）", modifier = Modifier.fillMaxWidth()) }

                    if (tx.type == TransactionType.EXPENSE) {
                        TextButton(
                            onClick = {
                                actionTargetTx = null
                                refundTargetTx = tx
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text(if (tx.hasRefund) "修改退款 / 报销" else "退款 / 报销冲抵", modifier = Modifier.fillMaxWidth(), color = WarnOrange) }
                    }

                    if (!tx.receiptImageName.isNullOrBlank()) {
                        TextButton(
                            onClick = {
                                actionTargetTx = null
                                viewingReceiptBitmap = repo.loadReceiptBitmap(tx.receiptImageName)
                            },
                            modifier = Modifier.fillMaxWidth()
                        ) { Text("查看小票图", modifier = Modifier.fillMaxWidth()) }
                    }

                    TextButton(
                        onClick = {
                            actionTargetTx = null
                            onEditTransaction(tx)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("编辑账单", modifier = Modifier.fillMaxWidth()) }

                    TextButton(
                        onClick = {
                            actionTargetTx = null
                            repo.deleteTransaction(tx.id)
                        },
                        modifier = Modifier.fillMaxWidth()
                    ) { Text("删除账单", modifier = Modifier.fillMaxWidth(), color = DangerRed) }
                }
            },
            confirmButton = { TextButton(onClick = { actionTargetTx = null }) { Text("取消") } }
        )
    }

    refundTargetTx?.let { tx ->
        RefundTransactionDialog(
            repo = repo,
            transaction = tx,
            onDismiss = { refundTargetTx = null }
        )
    }

    viewingReceiptBitmap?.let { bmp ->
        ReceiptViewerDialog(
            bitmap = bmp,
            onDismiss = { viewingReceiptBitmap = null }
        )
    }
}

@Composable
private fun FilterPanelCard(
    repo: LedgerRepository,
    accent: Color,
    privacy: Boolean,
    searchAllTime: Boolean,
    onToggleAllTime: () -> Unit,
    filterType: TransactionType?,
    onTypeChange: (TransactionType?) -> Unit,
    filterCategoryId: String?,
    onCategoryChange: (String?) -> Unit,
    filterAccountId: String?,
    onAccountChange: (String?) -> Unit,
    filterTag: String?,
    onTagChange: (String?) -> Unit,
    hasActiveFilter: Boolean,
    onReset: () -> Unit,
    resultCount: Int,
    filteredExpense: Double,
    filteredIncome: Double
) {
    var typeMenu by remember { mutableStateOf(false) }
    var catMenu by remember { mutableStateOf(false) }
    var accMenu by remember { mutableStateOf(false) }
    var tagMenu by remember { mutableStateOf(false) }

    val availableCats = if (filterType != null) repo.categories.filter { it.type == filterType } else repo.categories
    val allTags = repo.allTags

    Surface(shape = RoundedCornerShape(14.dp), color = MaterialTheme.colorScheme.surface) {
        Column(modifier = Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(7.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                FilterChipPill(
                    text = if (searchAllTime) "全部时间" else "仅本月",
                    active = searchAllTime,
                    accent = accent,
                    onClick = onToggleAllTime
                )

                Box {
                    FilterChipPill(
                        text = filterType?.title ?: "收支",
                        active = filterType != null,
                        accent = accent,
                        onClick = { typeMenu = true }
                    )
                    DropdownMenu(expanded = typeMenu, onDismissRequest = { typeMenu = false }) {
                        DropdownMenuItem(text = { Text("全部类型") }, onClick = { onTypeChange(null); typeMenu = false })
                        TransactionType.entries.forEach { t ->
                            DropdownMenuItem(text = { Text(t.title) }, onClick = { onTypeChange(t); typeMenu = false })
                        }
                    }
                }

                Box {
                    val catName = filterCategoryId?.let { id -> repo.categories.firstOrNull { it.id == id }?.name }
                    FilterChipPill(
                        text = catName ?: "分类",
                        active = filterCategoryId != null,
                        accent = accent,
                        onClick = { catMenu = true }
                    )
                    DropdownMenu(expanded = catMenu, onDismissRequest = { catMenu = false }) {
                        DropdownMenuItem(text = { Text("全部分类") }, onClick = { onCategoryChange(null); catMenu = false })
                        availableCats.forEach { c ->
                            DropdownMenuItem(text = { Text(c.name) }, onClick = { onCategoryChange(c.id); catMenu = false })
                        }
                    }
                }

                if (repo.accounts.isNotEmpty()) {
                    Box {
                        val accName = repo.accountFor(filterAccountId)?.name
                        FilterChipPill(
                            text = accName ?: "账户",
                            active = filterAccountId != null,
                            accent = accent,
                            onClick = { accMenu = true }
                        )
                        DropdownMenu(expanded = accMenu, onDismissRequest = { accMenu = false }) {
                            DropdownMenuItem(text = { Text("全部账户") }, onClick = { onAccountChange(null); accMenu = false })
                            repo.accounts.forEach { a ->
                                DropdownMenuItem(text = { Text(a.name) }, onClick = { onAccountChange(a.id); accMenu = false })
                            }
                        }
                    }
                }

                if (allTags.isNotEmpty()) {
                    Box {
                        FilterChipPill(
                            text = filterTag?.let { "#$it" } ?: "#标签",
                            active = filterTag != null,
                            accent = accent,
                            onClick = { tagMenu = true }
                        )
                        DropdownMenu(expanded = tagMenu, onDismissRequest = { tagMenu = false }) {
                            DropdownMenuItem(text = { Text("全部标签") }, onClick = { onTagChange(null); tagMenu = false })
                            allTags.forEach { t ->
                                DropdownMenuItem(text = { Text("#$t") }, onClick = { onTagChange(t); tagMenu = false })
                            }
                        }
                    }
                }

                if (hasActiveFilter) {
                    Text(
                        "重置",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = DangerRed,
                        modifier = Modifier.clickable(onClick = onReset).padding(horizontal = 6.dp, vertical = 4.dp)
                    )
                }
            }

            if (hasActiveFilter) {
                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                val net = filteredIncome - filteredExpense
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("共 $resultCount 笔", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                    if (filteredExpense > 0) {
                        Text("支 ${Formatters.maskedCurrency(filteredExpense, privacy)}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    if (filteredIncome > 0) {
                        Text("收 ${Formatters.maskedCurrency(filteredIncome, privacy)}", fontSize = 12.sp, color = PositiveGreen)
                    }
                    Spacer(Modifier.weight(1f))
                    if (filteredExpense > 0 && filteredIncome > 0) {
                        Text("净 ${Formatters.maskedCurrency(net, privacy)}", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = if (net >= 0) MaterialTheme.colorScheme.onSurface else DangerRed)
                    }
                }
            }
        }
    }
}

@Composable
private fun FilterChipPill(
    text: String,
    active: Boolean,
    accent: Color,
    onClick: () -> Unit
) {
    Box(
        modifier = Modifier
            .clip(CircleShape)
            .background(if (active) accent.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant)
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 6.dp)
    ) {
        Text(
            text = text,
            fontSize = 12.sp,
            fontWeight = FontWeight.Medium,
            color = if (active) accent else MaterialTheme.colorScheme.onSurface
        )
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun TransactionRowItem(
    repo: LedgerRepository,
    tx: Transaction,
    privacy: Boolean,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)? = null
) {
    val cat = repo.categoryFor(tx.categoryId, tx.type)
    val accName = repo.accountFor(tx.accountId)?.name
    val accent = MaterialTheme.colorScheme.primary

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .combinedClickable(
                onClick = onClick,
                onLongClick = onLongClick
            )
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
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(cat.name, fontSize = 15.sp, fontWeight = FontWeight.Medium)
                if (!tx.receiptImageName.isNullOrBlank()) {
                    Icon(
                        Icons.Rounded.Image,
                        contentDescription = "有小票图",
                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.size(13.dp)
                    )
                }
                tx.tags.take(2).forEach { tag ->
                    Text(
                        text = "#$tag",
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Medium,
                        color = accent,
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(accent.copy(alpha = 0.12f))
                            .padding(horizontal = 5.dp, vertical = 1.dp)
                    )
                }
            }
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
        Column(horizontalAlignment = Alignment.End) {
            Text(
                text = Formatters.maskedSignedCurrency(tx.netAmount, tx.type, privacy),
                fontSize = 15.sp,
                fontWeight = FontWeight.SemiBold,
                textDecoration = if (tx.isFullyRefunded) TextDecoration.LineThrough else TextDecoration.None,
                color = when {
                    tx.isFullyRefunded -> MaterialTheme.colorScheme.onSurfaceVariant
                    tx.type == TransactionType.INCOME -> PositiveGreen
                    else -> MaterialTheme.colorScheme.onSurface
                }
            )
            if (tx.hasRefund) {
                Text(
                    text = if (privacy) "已退款" else if (tx.isFullyRefunded) "已全额退款" else "已退 ${Formatters.currency(tx.effectiveRefunded)}",
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Medium,
                    color = PositiveGreen
                )
            }
        }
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
    val leadingBlanks = firstDay.dayOfWeek.value % 7
    val dayTotals = remember(transactions) {
        val map = mutableMapOf<Int, Pair<Double, Double>>()
        for (tx in transactions) {
            val d = Formatters.localDate(tx.dateMillis).dayOfMonth
            val cur = map[d] ?: (0.0 to 0.0)
            map[d] = if (tx.type == TransactionType.EXPENSE) (cur.first + tx.netAmount) to cur.second else cur.first to (cur.second + tx.netAmount)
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
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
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
                    repeat(7 - week.size) { Spacer(Modifier.weight(1f).height(44.dp)) }
                }
            }
        }
    }
}
