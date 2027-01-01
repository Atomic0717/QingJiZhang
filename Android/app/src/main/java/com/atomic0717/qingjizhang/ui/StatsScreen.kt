package com.atomic0717.qingjizhang.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.atomic0717.qingjizhang.data.*
import java.time.LocalDate
import java.time.YearMonth
import java.util.Locale
import kotlin.math.abs

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun StatsScreen(
    repo: LedgerRepository,
    onEditTransaction: (Transaction) -> Unit,
    onQuickAddForCategory: (Category) -> Unit
) {
    val accent = MaterialTheme.colorScheme.primary
    var pageMode by remember { mutableStateOf("charts") } // "charts" | "categories"

    // Charts state
    var isYearScope by remember { mutableStateOf(false) }
    var selectedType by remember { mutableStateOf(TransactionType.EXPENSE) }
    var selectedMonth by remember { mutableStateOf(YearMonth.now()) }
    var drilldownCategory by remember { mutableStateOf<Category?>(null) }
    var drilldownTag by remember { mutableStateOf<String?>(null) }

    // Categories state
    var catType by remember { mutableStateOf(TransactionType.EXPENSE) }
    var catAllTime by remember { mutableStateOf(false) }
    var catCustomOrder by remember { mutableStateOf(false) }
    var showHiddenCats by remember { mutableStateOf(false) }
    var showAddCatDialog by remember { mutableStateOf(false) }
    var editingCategory by remember { mutableStateOf<Category?>(null) }
    var inspectingCategory by remember { mutableStateOf<Category?>(null) }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            CenterAlignedTopAppBar(
                colors = TopAppBarDefaults.centerAlignedTopAppBarColors(containerColor = MaterialTheme.colorScheme.background),
                title = {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(MaterialTheme.colorScheme.surfaceVariant)
                            .padding(3.dp)
                    ) {
                        listOf("charts" to "图表", "categories" to "分类").forEach { (key, label) ->
                            val sel = pageMode == key
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(if (sel) MaterialTheme.colorScheme.surface else Color.Transparent)
                                    .clickable { pageMode = key }
                                    .padding(horizontal = 20.dp, vertical = 5.dp)
                            ) {
                                Text(
                                    label,
                                    fontSize = 13.sp,
                                    fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal,
                                    color = if (sel) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }
                    }
                },
                actions = {
                    if (pageMode == "categories") {
                        IconButton(onClick = { showAddCatDialog = true }) {
                            Icon(Icons.Rounded.Add, contentDescription = "新增分类", tint = accent)
                        }
                    }
                }
            )
        }
    ) { innerPadding ->
        if (pageMode == "charts") {
            ChartsBody(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(horizontal = 16.dp),
                repo = repo,
                accent = accent,
                isYearScope = isYearScope,
                onScopeChange = { isYearScope = it },
                selectedType = selectedType,
                onTypeChange = { selectedType = it },
                selectedMonth = selectedMonth,
                onMonthShift = { delta ->
                    selectedMonth = if (isYearScope) selectedMonth.plusYears(delta.toLong()) else selectedMonth.plusMonths(delta.toLong())
                },
                onDrilldown = { drilldownCategory = it },
                onDrilldownTag = { drilldownTag = it },
                onEditTransaction = onEditTransaction
            )
        } else {
            CategoriesBody(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(horizontal = 16.dp),
                repo = repo,
                accent = accent,
                catType = catType,
                onTypeChange = { catType = it },
                allTime = catAllTime,
                onAllTimeChange = { catAllTime = it },
                customOrder = catCustomOrder,
                onToggleSort = { catCustomOrder = !catCustomOrder },
                showHidden = showHiddenCats,
                onToggleHiddenSection = { showHiddenCats = !showHiddenCats },
                onInspectCategory = { inspectingCategory = it },
                onEditCategory = { editingCategory = it }
            )
        }
    }

    // Charts Drilldown Dialog
    drilldownCategory?.let { cat ->
        val scoped = if (isYearScope) repo.transactionsInYear(selectedMonth.year) else repo.transactionsInMonth(selectedMonth)
        val items = scoped.filter { it.type == selectedType && it.categoryId == cat.id }
        val periodLabel = if (isYearScope) "${selectedMonth.year}年" else "${selectedMonth.year}年${selectedMonth.monthValue}月"
        CategoryTxListDialog(
            repo = repo,
            category = cat,
            periodLabel = periodLabel,
            items = items,
            onDismiss = { drilldownCategory = null },
            onQuickAdd = {
                drilldownCategory = null
                onQuickAddForCategory(cat)
            },
            onEditCategory = {
                drilldownCategory = null
                editingCategory = cat
            },
            onEditTx = {
                drilldownCategory = null
                onEditTransaction(it)
            }
        )
    }

    // Tag Drilldown Dialog
    drilldownTag?.let { tag ->
        val scopedAll = if (isYearScope) repo.transactionsInYear(selectedMonth.year) else repo.transactionsInMonth(selectedMonth)
        val items = scopedAll.filter { tag in it.tags }
        val periodLabel = if (isYearScope) "${selectedMonth.year}年" else "${selectedMonth.year}年${selectedMonth.monthValue}月"
        val expTotal = items.filter { it.type == TransactionType.EXPENSE }.sumOf { it.netAmount }
        val incTotal = items.filter { it.type == TransactionType.INCOME }.sumOf { it.netAmount }
        AlertDialog(
            onDismissRequest = { drilldownTag = null },
            title = { Text("$periodLabel · #$tag", fontSize = 16.sp, fontWeight = FontWeight.SemiBold) },
            text = {
                Column(modifier = Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("支 ${Formatters.currency(expTotal)}", fontSize = 16.sp, fontWeight = FontWeight.Bold)
                        if (incTotal > 0) Text("收 ${Formatters.currency(incTotal)}", fontSize = 14.sp, color = PositiveGreen, fontWeight = FontWeight.SemiBold)
                    }
                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                    items.take(25).forEach { tx ->
                        val cat = repo.categoryFor(tx.categoryId, tx.type)
                        Row(
                            modifier = Modifier.fillMaxWidth().clickable {
                                drilldownTag = null
                                onEditTransaction(tx)
                            }.padding(vertical = 4.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(tx.note.ifBlank { cat.name }, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                                Text("${cat.name} · ${Formatters.shortDate(tx.dateMillis)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Text(
                                Formatters.signedCurrency(tx.netAmount, tx.type),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = if (tx.type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                            )
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { drilldownTag = null }) { Text("完成") } }
        )
    }

    // Categories Tab Inspect Dialog
    inspectingCategory?.let { cat ->
        val scoped = if (catAllTime) repo.transactions else repo.transactionsInMonth(YearMonth.now())
        val items = scoped.filter { it.type == cat.type && it.categoryId == cat.id }
        CategoryTxListDialog(
            repo = repo,
            category = cat,
            periodLabel = if (catAllTime) "全部" else "本月",
            items = items,
            onDismiss = { inspectingCategory = null },
            onQuickAdd = {
                inspectingCategory = null
                onQuickAddForCategory(cat)
            },
            onEditCategory = {
                inspectingCategory = null
                editingCategory = cat
            },
            onEditTx = {
                inspectingCategory = null
                onEditTransaction(it)
            },
            onHideOrDelete = { action ->
                inspectingCategory = null
                if (action == "hide") repo.toggleCategoryHidden(cat.id)
                else if (action == "delete") repo.deleteCategory(cat.id)
            }
        )
    }

    if (showAddCatDialog || editingCategory != null) {
        CategoryEditorDialog(
            initialType = editingCategory?.type ?: catType,
            editing = editingCategory,
            onDismiss = {
                showAddCatDialog = false
                editingCategory = null
            },
            onSave = { name, type, icon, colorHex, budget ->
                val cur = editingCategory
                if (cur != null) {
                    repo.updateCategory(cur.copy(name = name, icon = icon, colorHex = colorHex, monthlyBudget = budget))
                } else {
                    repo.addCategory(name, icon, colorHex, type, budget)
                }
                showAddCatDialog = false
                editingCategory = null
            }
        )
    }
}

@Composable
private fun ChartsBody(
    modifier: Modifier,
    repo: LedgerRepository,
    accent: Color,
    isYearScope: Boolean,
    onScopeChange: (Boolean) -> Unit,
    selectedType: TransactionType,
    onTypeChange: (TransactionType) -> Unit,
    selectedMonth: YearMonth,
    onMonthShift: (Int) -> Unit,
    onDrilldown: (Category) -> Unit,
    onDrilldownTag: (String) -> Unit,
    onEditTransaction: (Transaction) -> Unit
) {
    val allPeriodTx = remember(repo.transactions, isYearScope, selectedMonth) {
        if (isYearScope) repo.transactionsInYear(selectedMonth.year) else repo.transactionsInMonth(selectedMonth)
    }
    val scoped = remember(allPeriodTx, selectedType) {
        allPeriodTx.filter { it.type == selectedType }
    }
    val periodExpense = remember(allPeriodTx) {
        allPeriodTx.filter { it.type == TransactionType.EXPENSE }.sumOf { it.netAmount }
    }
    val periodIncome = remember(allPeriodTx) {
        allPeriodTx.filter { it.type == TransactionType.INCOME }.sumOf { it.netAmount }
    }
    val periodTagStats = remember(allPeriodTx) { repo.tagStats(allPeriodTx) }

    val prevTotal = remember(repo.transactions, isYearScope, selectedMonth, selectedType) {
        val prevBase = if (isYearScope) repo.transactionsInYear(selectedMonth.year - 1) else repo.transactionsInMonth(selectedMonth.minusMonths(1))
        prevBase.filter { it.type == selectedType }.sumOf { it.netAmount }
    }

    val total = scoped.sumOf { it.netAmount }
    val today = LocalDate.now()
    val avg = if (total <= 0) 0.0 else if (isYearScope) {
        val months = if (selectedMonth.year == today.year) today.monthValue.coerceAtLeast(1) else 12
        total / months
    } else {
        val days = if (selectedMonth == YearMonth.now()) today.dayOfMonth.coerceAtLeast(1) else selectedMonth.lengthOfMonth()
        total / days
    }

    val catStats = remember(scoped, repo.categories) {
        if (total <= 0) emptyList()
        else scoped.groupBy { it.categoryId }.mapNotNull { (catId, list) ->
            val sum = list.sumOf { it.netAmount }
            if (sum <= 0.0) null else Triple(repo.categoryFor(catId, selectedType), sum, list.size)
        }.sortedByDescending { it.second }
    }

    val top5 = remember(scoped) { scoped.filter { it.netAmount > 0.0 }.sortedByDescending { it.netAmount }.take(5) }
    val qingTheme = LocalQingTheme.current
    val showYearlyHero = isYearScope && allPeriodTx.isNotEmpty()

    LazyColumn(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(12.dp),
        contentPadding = PaddingValues(bottom = 24.dp)
    ) {
        // Controls
        item {
            Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Row(
                            modifier = Modifier.clip(RoundedCornerShape(8.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(2.dp)
                        ) {
                            listOf(false to "按月", true to "按年").forEach { (yr, label) ->
                                val sel = isYearScope == yr
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(6.dp))
                                        .background(if (sel) MaterialTheme.colorScheme.surface else Color.Transparent)
                                        .clickable { onScopeChange(yr) }
                                        .padding(horizontal = 14.dp, vertical = 5.dp)
                                ) { Text(label, fontSize = 12.sp, fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal) }
                            }
                        }
                        Row(
                            modifier = Modifier.clip(RoundedCornerShape(8.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(2.dp)
                        ) {
                            TransactionType.entries.forEach { t ->
                                val sel = selectedType == t
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(6.dp))
                                        .background(if (sel) MaterialTheme.colorScheme.surface else Color.Transparent)
                                        .clickable { onTypeChange(t) }
                                        .padding(horizontal = 14.dp, vertical = 5.dp)
                                ) { Text(t.title, fontSize = 12.sp, fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal) }
                            }
                        }
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        IconButton(onClick = { onMonthShift(-1) }, modifier = Modifier.size(32.dp)) {
                            Icon(Icons.Rounded.ChevronLeft, contentDescription = null)
                        }
                        Text(
                            if (isYearScope) "${selectedMonth.year}年" else "${selectedMonth.year}年${selectedMonth.monthValue}月",
                            fontWeight = FontWeight.SemiBold,
                            fontSize = 15.sp
                        )
                        IconButton(onClick = { onMonthShift(1) }, modifier = Modifier.size(32.dp)) {
                            Icon(Icons.Rounded.ChevronRight, contentDescription = null)
                        }
                    }
                }
            }
        }

        // Yearly Balance Summary Card (Hero Gradient in Immersive, Pure Surface in Classic)
        if (showYearlyHero) {
            item {
                val netBalance = periodIncome - periodExpense
                val savingsRate = if (periodIncome > 0 && netBalance > 0) (netBalance / periodIncome * 100.0) else null
                if (qingTheme.isImmersive) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(18.dp))
                            .background(qingTheme.heroGradient)
                    ) {
                        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("${selectedMonth.year}年收支总览", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = qingTheme.heroPrimaryText)
                                if (savingsRate != null) {
                                    Text(
                                        text = String.format(Locale.US, "结余率 %.1f%%", savingsRate),
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = qingTheme.heroPrimaryText,
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .background(qingTheme.heroSubtleSurface)
                                            .padding(horizontal = 8.dp, vertical = 2.dp)
                                    )
                                }
                            }
                            Row(modifier = Modifier.fillMaxWidth()) {
                                HeroMetricCol("全年支出", Formatters.currency(periodExpense), qingTheme.heroPrimaryText, qingTheme.heroSecondaryText, Modifier.weight(1f))
                                HeroMetricCol("全年收入", Formatters.currency(periodIncome), qingTheme.heroPrimaryText, qingTheme.heroSecondaryText, Modifier.weight(1f))
                                HeroMetricCol("全年结余", Formatters.currency(netBalance), if (netBalance >= 0) qingTheme.heroPrimaryText else qingTheme.heroAlertText, qingTheme.heroSecondaryText, Modifier.weight(1f))
                            }
                        }
                    }
                } else {
                    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("${selectedMonth.year}年收支总览", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                if (savingsRate != null) {
                                    Text(
                                        text = String.format(Locale.US, "结余率 %.1f%%", savingsRate),
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = PositiveGreen,
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .background(PositiveGreen.copy(alpha = 0.14f))
                                            .padding(horizontal = 8.dp, vertical = 2.dp)
                                    )
                                }
                            }
                            Row(modifier = Modifier.fillMaxWidth()) {
                                MetricCol("全年支出", Formatters.currency(periodExpense), MaterialTheme.colorScheme.onSurface, Modifier.weight(1f))
                                MetricCol("全年收入", Formatters.currency(periodIncome), PositiveGreen, Modifier.weight(1f))
                                MetricCol("全年结余", Formatters.currency(netBalance), if (netBalance >= 0) accent else DangerRed, Modifier.weight(1f))
                            }
                        }
                    }
                }
            }
        }

        // Overview + MoM/YoY Comparison (Hero Card only when Immersive & Yearly card is not shown)
        item {
            if (qingTheme.isImmersive && !showYearlyHero) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(qingTheme.heroGradient)
                ) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(modifier = Modifier.fillMaxWidth()) {
                            HeroMetricCol("总${selectedType.title}", Formatters.currency(total), qingTheme.heroPrimaryText, qingTheme.heroSecondaryText, Modifier.weight(1f))
                            HeroMetricCol("记账笔数", "${scoped.size} 笔", qingTheme.heroPrimaryText, qingTheme.heroSecondaryText, Modifier.weight(1f))
                            HeroMetricCol(if (isYearScope) "月均" else "日均", Formatters.currency(avg), qingTheme.heroPrimaryText, qingTheme.heroSecondaryText, Modifier.weight(1f))
                        }
                        if (total > 0 || prevTotal > 0) {
                            HorizontalDivider(color = qingTheme.heroDivider)
                            val prevName = if (isYearScope) "去年" else "上月"
                            if (prevTotal <= 0) {
                                Text("${prevName}暂无${selectedType.title}记录可供对比", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                            } else {
                                val diff = total - prevTotal
                                val pct = abs(diff) / prevTotal * 100.0
                                val up = diff > 0.005
                                val down = diff < -0.005
                                val verb = if (selectedType == TransactionType.EXPENSE) (if (up) "多花" else "少花") else (if (up) "多收" else "少收")
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text(
                                        text = if (up || down) "较$prevName$verb ${Formatters.currency(abs(diff))}" else "与${prevName}持平",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Medium,
                                        color = qingTheme.heroPrimaryText
                                    )
                                    if (up || down) {
                                        Text(
                                            text = String.format(Locale.US, "%s%.1f%%", if (up) "+" else "-", pct),
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = qingTheme.heroPrimaryText,
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .background(qingTheme.heroSubtleSurface)
                                                .padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(modifier = Modifier.fillMaxWidth()) {
                            MetricCol("总${selectedType.title}", Formatters.currency(total), if (selectedType == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface, Modifier.weight(1f))
                            MetricCol("记账笔数", "${scoped.size} 笔", MaterialTheme.colorScheme.onSurface, Modifier.weight(1f))
                            MetricCol(if (isYearScope) "月均" else "日均", Formatters.currency(avg), MaterialTheme.colorScheme.onSurface, Modifier.weight(1f))
                        }
                        if (total > 0 || prevTotal > 0) {
                            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                            val prevName = if (isYearScope) "去年" else "上月"
                            if (prevTotal <= 0) {
                                Text("${prevName}暂无${selectedType.title}记录可供对比", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            } else {
                                val diff = total - prevTotal
                                val pct = abs(diff) / prevTotal * 100.0
                                val up = diff > 0.005
                                val down = diff < -0.005
                                val verb = if (selectedType == TransactionType.EXPENSE) (if (up) "多花" else "少花") else (if (up) "多收" else "少收")
                                val badgeColor = when {
                                    !up && !down -> MaterialTheme.colorScheme.onSurfaceVariant
                                    selectedType == TransactionType.EXPENSE -> if (down) PositiveGreen else DangerRed
                                    else -> if (up) PositiveGreen else WarnOrange
                                }
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text(
                                        text = if (up || down) "较$prevName$verb ${Formatters.currency(abs(diff))}" else "与${prevName}持平",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Medium
                                    )
                                    if (up || down) {
                                        Text(
                                            text = String.format(Locale.US, "%s%.1f%%", if (up) "+" else "-", pct),
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = badgeColor,
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .background(badgeColor.copy(alpha = 0.14f))
                                                .padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if (scoped.isEmpty()) {
            item {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(40.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Icon(Icons.Rounded.PieChart, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f), modifier = Modifier.size(40.dp))
                        Spacer(Modifier.height(8.dp))
                        Text("暂无统计数据", fontWeight = FontWeight.SemiBold)
                        Text("该时间段内还没有${selectedType.title}记录", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        } else {
            // Donut Chart
            item {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("分类占比", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                        Box(modifier = Modifier.fillMaxWidth().height(190.dp), contentAlignment = Alignment.Center) {
                            Canvas(modifier = Modifier.size(174.dp)) {
                                val strokeWidth = 30.dp.toPx()
                                val arcSize = Size(size.width - strokeWidth, size.height - strokeWidth)
                                val topLeft = Offset(strokeWidth / 2, strokeWidth / 2)
                                var startAngle = -90f
                                val gap = if (catStats.size > 1) 2.5f else 0f
                                catStats.forEach { (cat, amt, _) ->
                                    val sweep = ((amt / total) * 360.0).toFloat()
                                    drawArc(
                                        color = cat.color,
                                        startAngle = startAngle + gap / 2f,
                                        sweepAngle = (sweep - gap).coerceAtLeast(1f),
                                        useCenter = false,
                                        topLeft = topLeft,
                                        size = arcSize,
                                        style = Stroke(width = strokeWidth, cap = StrokeCap.Butt)
                                    )
                                    startAngle += sweep
                                }
                            }
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("总${selectedType.title}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(Formatters.currency(total), fontSize = 15.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                        catStats.take(8).chunked(2).forEach { pair ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                pair.forEach { (cat, amt, _) ->
                                    Row(
                                        modifier = Modifier.weight(1f),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.SpaceBetween
                                    ) {
                                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                            Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(cat.color))
                                            Text(cat.name, fontSize = 12.sp, maxLines = 1)
                                        }
                                        Text(String.format(Locale.US, "%.1f%%", amt / total * 100), fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                }
                                if (pair.size == 1) Spacer(Modifier.weight(1f))
                            }
                        }
                    }
                }
            }

            // Trend Bar Chart
            item {
                val buckets = if (isYearScope) 12 else selectedMonth.lengthOfMonth()
                val values = DoubleArray(buckets)
                scoped.forEach { tx ->
                    val d = Formatters.localDate(tx.dateMillis)
                    val idx = if (isYearScope) d.monthValue - 1 else d.dayOfMonth - 1
                    if (idx in 0 until buckets) values[idx] += tx.netAmount
                }
                val maxVal = (values.maxOrNull() ?: 0.0).coerceAtLeast(1.0)
                val barColor = if (selectedType == TransactionType.EXPENSE) accent else PositiveGreen

                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(if (isYearScope) "每月趋势" else "每日趋势", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                        Row(
                            modifier = Modifier.fillMaxWidth().height(120.dp),
                            verticalAlignment = Alignment.Bottom,
                            horizontalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            for (i in 0 until buckets) {
                                val fraction = (values[i] / maxVal).toFloat()
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .fillMaxHeight(if (values[i] > 0) fraction.coerceAtLeast(0.05f) else 0f)
                                        .clip(RoundedCornerShape(topStart = 3.dp, topEnd = 3.dp))
                                        .background(barColor)
                                )
                            }
                        }
                        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            val labels = if (isYearScope) listOf("1月", "4月", "8月", "12月") else listOf("1日", "10日", "20日", "${buckets}日")
                            labels.forEach { Text(it, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant) }
                        }
                    }
                }
            }

            // Category Ranking (Clickable Drilldown)
            item {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("分类排行", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                            Text("点击查看明细", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        catStats.forEach { (cat, amt, count) ->
                            val ratio = (amt / total).toFloat()
                            Row(
                                modifier = Modifier.fillMaxWidth().clickable { onDrilldown(cat) },
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Box(
                                    modifier = Modifier.size(34.dp).clip(CircleShape).background(cat.color.copy(alpha = 0.14f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(iconVectorFor(cat.icon), contentDescription = null, tint = cat.color, modifier = Modifier.size(16.dp))
                                }
                                Spacer(Modifier.width(10.dp))
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text(cat.name, fontSize = 14.sp, fontWeight = FontWeight.Medium)
                                        Text("${count}笔", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    LinearProgressIndicator(
                                        progress = { ratio.coerceIn(0.04f, 1f) },
                                        modifier = Modifier.fillMaxWidth().height(5.dp).clip(CircleShape),
                                        color = cat.color,
                                        trackColor = MaterialTheme.colorScheme.surfaceVariant
                                    )
                                }
                                Spacer(Modifier.width(10.dp))
                                Column(horizontalAlignment = Alignment.End) {
                                    Text(Formatters.currency(amt), fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                                    Text(String.format(Locale.US, "%.1f%%", ratio * 100), fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                        }
                    }
                }
            }

            // Top 5 Largest
            item {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("单笔大额 Top ${top5.size}", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                        top5.forEachIndexed { idx, tx ->
                            val cat = repo.categoryFor(tx.categoryId, tx.type)
                            Row(
                                modifier = Modifier.fillMaxWidth().clickable { onEditTransaction(tx) }.padding(vertical = 2.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(if (idx < 3) accent.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text("${idx + 1}", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = if (idx < 3) accent else MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Spacer(Modifier.width(10.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(tx.note.ifBlank { cat.name }, fontSize = 14.sp, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text("${cat.name} · ${Formatters.shortDate(tx.dateMillis)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Text(Formatters.currency(tx.netAmount), fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }
        }

        // Optional #Tag Summary Card (hidden when no tags used in this period)
        if (periodTagStats.isNotEmpty()) {
            item {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("#标签 花销汇总", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                            Text("点击查明细", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        periodTagStats.forEachIndexed { idx, stat ->
                            Row(
                                modifier = Modifier.fillMaxWidth().clickable { onDrilldownTag(stat.tag) }.padding(vertical = 3.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = "#${stat.tag}",
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = accent,
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(accent.copy(alpha = 0.13f))
                                        .padding(horizontal = 10.dp, vertical = 4.dp)
                                )
                                Spacer(Modifier.width(8.dp))
                                Text("${stat.count} 笔", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Spacer(Modifier.weight(1f))
                                Column(horizontalAlignment = Alignment.End) {
                                    if (stat.expense > 0) Text("支 ${Formatters.currency(stat.expense)}", fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                                    if (stat.income > 0) Text("收 ${Formatters.currency(stat.income)}", fontSize = 11.sp, color = PositiveGreen)
                                }
                            }
                            if (idx < periodTagStats.lastIndex) {
                                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CategoriesBody(
    modifier: Modifier,
    repo: LedgerRepository,
    accent: Color,
    catType: TransactionType,
    onTypeChange: (TransactionType) -> Unit,
    allTime: Boolean,
    onAllTimeChange: (Boolean) -> Unit,
    customOrder: Boolean,
    onToggleSort: () -> Unit,
    showHidden: Boolean,
    onToggleHiddenSection: () -> Unit,
    onInspectCategory: (Category) -> Unit,
    onEditCategory: (Category) -> Unit
) {
    val visible = repo.visibleCategories(catType)
    val hidden = repo.hiddenCategories(catType)
    val scoped = remember(repo.transactions, catType, allTime) {
        val base = if (allTime) repo.transactions else repo.transactionsInMonth(YearMonth.now())
        base.filter { it.type == catType }
    }
    val monthExpenses = remember(repo.transactions) {
        repo.transactionsInMonth(YearMonth.now()).filter { it.type == TransactionType.EXPENSE }
    }
    val total = scoped.sumOf { it.netAmount }

    val summaries = remember(visible, scoped, customOrder, monthExpenses) {
        val list = visible.map { cat ->
            val txs = scoped.filter { it.categoryId == cat.id }
            val sum = txs.sumOf { it.netAmount }
            val mSpent = monthExpenses.filter { it.categoryId == cat.id }.sumOf { it.netAmount }
            QuadSummary(cat, sum, txs.size, if (total > 0) (sum / total).toFloat() else 0f, mSpent)
        }
        if (customOrder) list else list.sortedWith(compareByDescending<QuadSummary> { it.amount }.thenByDescending { it.count })
    }

    LazyColumn(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(12.dp),
        contentPadding = PaddingValues(bottom = 24.dp)
    ) {
        item {
            Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(3.dp)
                    ) {
                        TransactionType.entries.forEach { t ->
                            val sel = catType == t
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(if (sel) MaterialTheme.colorScheme.surface else Color.Transparent)
                                    .clickable { onTypeChange(t) }
                                    .padding(vertical = 6.dp),
                                contentAlignment = Alignment.Center
                            ) { Text(t.title, fontSize = 13.sp, fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal) }
                        }
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            listOf(false to "本月", true to "全部").forEach { (all, label) ->
                                val active = allTime == all
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(if (active) accent.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant)
                                        .clickable { onAllTimeChange(all) }
                                        .padding(horizontal = 12.dp, vertical = 5.dp)
                                ) {
                                    Text(label, fontSize = 12.sp, color = if (active) accent else MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                        }
                        Box(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(MaterialTheme.colorScheme.surfaceVariant)
                                .clickable { onToggleSort() }
                                .padding(horizontal = 10.dp, vertical = 5.dp)
                        ) {
                            Text(if (customOrder) "≡ 自定义顺序" else "⇅ 按金额排行", fontSize = 12.sp, fontWeight = FontWeight.Medium)
                        }
                    }
                }
            }
        }

        item {
            Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                Column {
                    summaries.forEachIndexed { idx, item ->
                        val cat = item.cat
                        val showBudget = cat.type == TransactionType.EXPENSE && cat.monthlyBudget > 0 && !allTime
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { onInspectCategory(cat) }
                                .padding(horizontal = 14.dp, vertical = 11.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Box(
                                    modifier = Modifier.size(38.dp).clip(CircleShape).background(cat.color.copy(alpha = 0.15f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(iconVectorFor(cat.icon), contentDescription = null, tint = cat.color, modifier = Modifier.size(18.dp))
                                }
                                Spacer(Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                        Text(cat.name, fontSize = 15.sp, fontWeight = FontWeight.Medium)
                                        if (cat.isCustom) {
                                            Text("自定义", fontSize = 10.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                        if (item.count > 0) {
                                            Text("${item.count}笔", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                    if (item.amount > 0) {
                                        LinearProgressIndicator(
                                            progress = { item.ratio.coerceIn(0.05f, 1f) },
                                            modifier = Modifier.fillMaxWidth().height(4.dp).clip(CircleShape),
                                            color = cat.color,
                                            trackColor = MaterialTheme.colorScheme.surfaceVariant
                                        )
                                    }
                                }
                                Spacer(Modifier.width(8.dp))
                                if (customOrder) {
                                    Row {
                                        IconButton(onClick = { repo.moveVisibleCategory(catType, cat.id, -1) }, modifier = Modifier.size(30.dp)) {
                                            Icon(Icons.Rounded.KeyboardArrowUp, contentDescription = "上移", modifier = Modifier.size(18.dp))
                                        }
                                        IconButton(onClick = { repo.moveVisibleCategory(catType, cat.id, 1) }, modifier = Modifier.size(30.dp)) {
                                            Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = "下移", modifier = Modifier.size(18.dp))
                                        }
                                    }
                                } else {
                                    Column(horizontalAlignment = Alignment.End) {
                                        Text(
                                            Formatters.currency(item.amount),
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = if (item.amount == 0.0) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface
                                        )
                                        Text(
                                            if (item.amount > 0) String.format(Locale.US, "%.1f%%", item.ratio * 100) else "暂无记录",
                                            fontSize = 11.sp,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                            }

                            // Quiet per-category monthly budget (only shown when explicitly configured)
                            if (showBudget) {
                                val br = (item.monthSpent / cat.monthlyBudget).toFloat()
                                val isOver = br > 1f
                                val isWarn = br >= 0.8f && !isOver
                                val bColor = when {
                                    isOver -> DangerRed
                                    isWarn -> WarnOrange
                                    else -> accent
                                }
                                val rem = cat.monthlyBudget - item.monthSpent
                                Column(modifier = Modifier.padding(start = 50.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                        Text("月预算 ${Formatters.currency(cat.monthlyBudget)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        Text(
                                            if (isOver) "已超支 ${Formatters.currency(abs(rem))}" else "剩余 ${Formatters.currency(rem)}",
                                            fontSize = 11.sp,
                                            color = if (isOver) DangerRed else MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                    LinearProgressIndicator(
                                        progress = { br.coerceIn(0f, 1f) },
                                        modifier = Modifier.fillMaxWidth().height(4.dp).clip(CircleShape),
                                        color = bColor,
                                        trackColor = MaterialTheme.colorScheme.surfaceVariant
                                    )
                                }
                            }
                        }
                        if (idx < summaries.lastIndex) {
                            HorizontalDivider(modifier = Modifier.padding(start = 64.dp), color = MaterialTheme.colorScheme.outlineVariant)
                        }
                    }
                }
            }
        }

        if (hidden.isNotEmpty()) {
            item {
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column {
                        Row(
                            modifier = Modifier.fillMaxWidth().clickable { onToggleHiddenSection() }.padding(14.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text("已隐藏分类（${hidden.size}）", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Icon(if (showHidden) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        if (showHidden) {
                            hidden.forEach { cat ->
                                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                        Icon(iconVectorFor(cat.icon), contentDescription = null, tint = cat.color.copy(alpha = 0.7f), modifier = Modifier.size(18.dp))
                                        Text(cat.name, fontSize = 14.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    TextButton(onClick = { repo.toggleCategoryHidden(cat.id) }) { Text("恢复") }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private data class QuadSummary(val cat: Category, val amount: Double, val count: Int, val ratio: Float, val monthSpent: Double)

@Composable
private fun MetricCol(title: String, value: String, color: Color, modifier: Modifier) {
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(title, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.height(3.dp))
        Text(value, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = color, maxLines = 1)
    }
}

@Composable
private fun HeroMetricCol(title: String, value: String, color: Color, labelColor: Color, modifier: Modifier) {
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(title, fontSize = 11.sp, color = labelColor)
        Spacer(Modifier.height(3.dp))
        Text(value, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = color, maxLines = 1)
    }
}

@Composable
private fun CategoryTxListDialog(
    repo: LedgerRepository,
    category: Category,
    periodLabel: String,
    items: List<Transaction>,
    onDismiss: () -> Unit,
    onQuickAdd: () -> Unit,
    onEditCategory: () -> Unit,
    onEditTx: (Transaction) -> Unit,
    onHideOrDelete: ((String) -> Unit)? = null
) {
    val total = items.sumOf { it.netAmount }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(iconVectorFor(category.icon), contentDescription = null, tint = category.color)
                Text("$periodLabel · ${category.name}", fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            }
        },
        text = {
            Column(modifier = Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text(Formatters.currency(total), fontSize = 22.sp, fontWeight = FontWeight.Bold)
                    Text("${items.size} 笔", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = onQuickAdd, modifier = Modifier.weight(1f)) { Text("+ 记一笔", fontSize = 12.sp) }
                    OutlinedButton(onClick = onEditCategory, modifier = Modifier.weight(1f)) { Text("编辑分类", fontSize = 12.sp) }
                }
                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                if (items.isEmpty()) {
                    Text("该分类暂无记录", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    items.take(25).forEach { tx ->
                        Row(
                            modifier = Modifier.fillMaxWidth().clickable { onEditTx(tx) }.padding(vertical = 4.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(tx.note.ifBlank { category.name }, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                                Text(Formatters.dateTime(tx.dateMillis), fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Text(
                                Formatters.signedCurrency(tx.netAmount, tx.type),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = if (tx.type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                            )
                        }
                    }
                }
                if (onHideOrDelete != null) {
                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        TextButton(onClick = { onHideOrDelete("hide") }) { Text("隐藏分类", fontSize = 12.sp) }
                        if (category.isCustom) {
                            TextButton(onClick = { onHideOrDelete("delete") }) { Text("删除分类", fontSize = 12.sp, color = DangerRed) }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("完成") } }
    )
}

@Composable
private fun CategoryEditorDialog(
    initialType: TransactionType,
    editing: Category?,
    onDismiss: () -> Unit,
    onSave: (String, TransactionType, String, String, Double) -> Unit
) {
    var name by remember { mutableStateOf(editing?.name.orEmpty()) }
    var type by remember { mutableStateOf(editing?.type ?: initialType) }
    var icon by remember { mutableStateOf(editing?.icon ?: "star.fill") }
    var colorHex by remember { mutableStateOf(editing?.colorHex ?: "2563EB") }
    var budgetText by remember { mutableStateOf(if (editing != null && editing.monthlyBudget > 0) Formatters.plainAmount(editing.monthlyBudget) else "") }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (editing != null) "编辑分类" else "新增分类") },
        text = {
            Column(modifier = Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                if (editing == null) {
                    Row(modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(2.dp)) {
                        TransactionType.entries.forEach { t ->
                            val sel = type == t
                            Box(
                                modifier = Modifier.weight(1f).clip(RoundedCornerShape(6.dp)).background(if (sel) MaterialTheme.colorScheme.surface else Color.Transparent)
                                    .clickable { type = t }.padding(vertical = 6.dp),
                                contentAlignment = Alignment.Center
                            ) { Text(t.title, fontSize = 13.sp) }
                        }
                    }
                }
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("分类名称（如：宠物、咖啡）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Text("选择颜色", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Category.selectableColors.chunked(7).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        row.forEach { hex ->
                            Box(
                                modifier = Modifier.size(28.dp).clip(CircleShape).background(parseHexColor(hex)).clickable { colorHex = hex },
                                contentAlignment = Alignment.Center
                            ) {
                                if (colorHex == hex) Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(15.dp))
                            }
                        }
                    }
                }
                Text("选择图标", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Category.selectableIcons.chunked(6).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        row.forEach { ic ->
                            val sel = icon == ic
                            Box(
                                modifier = Modifier.size(36.dp).clip(CircleShape)
                                    .background(if (sel) parseHexColor(colorHex) else MaterialTheme.colorScheme.surfaceVariant)
                                    .clickable { icon = ic },
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(iconVectorFor(ic), contentDescription = null, tint = if (sel) Color.White else MaterialTheme.colorScheme.onSurface, modifier = Modifier.size(18.dp))
                            }
                        }
                    }
                }
                if (type == TransactionType.EXPENSE) {
                    OutlinedTextField(
                        value = budgetText,
                        onValueChange = { budgetText = it },
                        label = { Text("月度分类预算（选填，留空不启用）", fontSize = 12.sp) },
                        prefix = { Text("¥") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        },
        confirmButton = {
            TextButton(
                enabled = name.trim().isNotEmpty(),
                onClick = {
                    val b = (budgetText.trim().toDoubleOrNull() ?: 0.0).coerceAtLeast(0.0)
                    onSave(name.trim(), type, icon, colorHex, if (type == TransactionType.EXPENSE) b else 0.0)
                }
            ) { Text(if (editing != null) "保存" else "添加") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("取消") } }
    )
}
