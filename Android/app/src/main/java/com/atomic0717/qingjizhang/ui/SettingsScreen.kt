package com.atomic0717.qingjizhang.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.atomic0717.qingjizhang.data.*
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    repo: LedgerRepository,
    onOpenBudgetEditor: () -> Unit,
    onOpenTipsGuide: () -> Unit,
    onOpenAppearance: () -> Unit,
    onExportCsv: () -> Unit,
    onExportJson: () -> Unit,
    onImportJson: () -> Unit,
    onImportExternalBill: () -> Unit
) {
    val qingTheme = LocalQingTheme.current
    val accent = qingTheme.accent
    val needsBackup = repo.needsBackupReminder()
    val effectiveColor = ThemeColorOption.resolved(repo.themeColor, repo.themeStyle)

    var showDataBackupDialog by remember { mutableStateOf(false) }
    var showRecurringDialog by remember { mutableStateOf(false) }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            CenterAlignedTopAppBar(
                colors = TopAppBarDefaults.centerAlignedTopAppBarColors(containerColor = MaterialTheme.colorScheme.background),
                title = { Text("设置", fontSize = 17.sp, fontWeight = FontWeight.SemiBold) }
            )
        }
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
            contentPadding = PaddingValues(bottom = 28.dp)
        ) {
            // Budget & Recurring
            item {
                SectionLabel("账本配置")
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column {
                        SettingsRow(
                            icon = Icons.Rounded.BarChart,
                            iconTint = accent,
                            title = "月度预算",
                            trailing = if (repo.monthlyBudget > 0) Formatters.currency(repo.monthlyBudget) else "未设置",
                            onClick = onOpenBudgetEditor
                        )
                        HorizontalDivider(modifier = Modifier.padding(start = 52.dp), color = MaterialTheme.colorScheme.outlineVariant)
                        val activeRules = repo.recurringRules.count { it.isEnabled }
                        SettingsRow(
                            icon = Icons.Rounded.Autorenew,
                            iconTint = accent,
                            title = "周期固定账单",
                            trailing = if (activeRules > 0) "$activeRules 条生效" else "未添加",
                            onClick = { showRecurringDialog = true }
                        )
                    }
                }
            }

            // Dedicated Appearance & Theme Entry (swapped before Data Management)
            item {
                SectionLabel("个性化")
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    SettingsRow(
                        icon = Icons.Rounded.Palette,
                        iconTint = accent,
                        title = "外观与主题",
                        trailing = "${repo.themeStyle.title} · ${effectiveColor.title}",
                        onClick = onOpenAppearance
                    )
                }
            }

            // Unified Data & Backup Entry
            item {
                SectionLabel("数据管理")
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    SettingsRow(
                        icon = Icons.Rounded.CloudDone,
                        iconTint = accent,
                        title = "数据与备份",
                        trailing = if (needsBackup) "建议备份" else "JSON / CSV",
                        trailingColor = if (needsBackup) WarnOrange else MaterialTheme.colorScheme.onSurfaceVariant,
                        showDot = needsBackup,
                        onClick = { showDataBackupDialog = true }
                    )
                }
            }

            // Lab: Tips Guide (placed right above About)
            item {
                SectionLabel("实验室")
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    SettingsRow(
                        icon = Icons.Rounded.Lightbulb,
                        iconTint = accent,
                        title = "使用提示",
                        trailing = "功能说明书",
                        onClick = onOpenTipsGuide
                    )
                }
            }

            // About
            item {
                SectionLabel("关于")
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 14.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text("应用版本", fontSize = 15.sp)
                            Text("轻记账 v1.4.3 (Android)", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        HorizontalDivider(modifier = Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant)
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text("跨平台数据互通", fontSize = 14.sp)
                            Text("兼容 iOS JSON v5", fontSize = 12.sp, color = PositiveGreen)
                        }
                    }
                }
            }
        }
    }

    if (showDataBackupDialog) {
        DataBackupDialog(
            repo = repo,
            onDismiss = { showDataBackupDialog = false },
            onExportCsv = {
                showDataBackupDialog = false
                onExportCsv()
            },
            onExportJson = {
                showDataBackupDialog = false
                onExportJson()
            },
            onImportJson = {
                showDataBackupDialog = false
                onImportJson()
            },
            onImportExternalBill = {
                showDataBackupDialog = false
                onImportExternalBill()
            }
        )
    }

    if (showRecurringDialog) {
        RecurringRulesDialog(
            repo = repo,
            onDismiss = { showRecurringDialog = false }
        )
    }
}

@Composable
private fun SectionLabel(text: String) {
    Text(
        text = text,
        fontSize = 12.sp,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(start = 6.dp, bottom = 6.dp)
    )
}

@Composable
private fun SettingsRow(
    icon: ImageVector,
    iconTint: Color,
    title: String,
    trailing: String,
    trailingColor: Color = MaterialTheme.colorScheme.onSurfaceVariant,
    showDot: Boolean = false,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, contentDescription = null, tint = iconTint, modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(14.dp))
        Text(title, fontSize = 15.sp, modifier = Modifier.weight(1f))
        Text(trailing, fontSize = 13.sp, color = trailingColor)
        if (showDot) {
            Spacer(Modifier.width(6.dp))
            Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(WarnOrange))
        }
        Spacer(Modifier.width(4.dp))
        Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(18.dp))
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AppearanceThemeDialog(
    repo: LedgerRepository,
    onDismiss: () -> Unit
) {
    val qingTheme = LocalQingTheme.current
    val isImmersive = qingTheme.isImmersive
    val effectiveColor = ThemeColorOption.resolved(repo.themeColor, repo.themeStyle)
    val availableColors = if (isImmersive) ThemeColorOption.entries else ThemeColorOption.classicColors

    val scope = rememberCoroutineScope()
    var rippleColor by remember { mutableStateOf(Color.Transparent) }
    val rippleProgress = remember { Animatable(0f) }
    val cardScale = remember { Animatable(1f) }

    fun triggerPreviewWave(color: Color) {
        rippleColor = color
        scope.launch {
            rippleProgress.snapTo(0f)
            rippleProgress.animateTo(1f, tween(480))
        }
        scope.launch {
            cardScale.snapTo(0.965f)
            cardScale.animateTo(1f, spring(dampingRatio = Spring.DampingRatioMediumBouncy, stiffness = Spring.StiffnessMediumLow))
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Scaffold(
            modifier = Modifier.fillMaxSize(),
            containerColor = MaterialTheme.colorScheme.background,
            topBar = {
                CenterAlignedTopAppBar(
                    colors = TopAppBarDefaults.centerAlignedTopAppBarColors(
                        containerColor = MaterialTheme.colorScheme.background
                    ),
                    navigationIcon = {
                        IconButton(onClick = onDismiss) {
                            Icon(Icons.Rounded.ArrowBack, contentDescription = "返回")
                        }
                    },
                    title = { Text("外观与主题", fontSize = 17.sp, fontWeight = FontWeight.SemiBold) }
                )
            }
        ) { innerPadding ->
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(horizontal = 16.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                contentPadding = PaddingValues(top = 6.dp, bottom = 28.dp)
            ) {
                // Live Preview Card with radial color ripple & spring bounce
                item {
                    SectionLabel("实时效果预览")
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .graphicsLayer {
                                    scaleX = cardScale.value
                                    scaleY = cardScale.value
                                }
                                .clip(RoundedCornerShape(18.dp))
                        ) {
                            if (isImmersive) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .background(qingTheme.heroGradient)
                                        .padding(16.dp)
                                ) {
                                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                            Text("本月支出", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                            Text(
                                                "筛选",
                                                fontSize = 11.sp,
                                                color = qingTheme.heroPrimaryText,
                                                modifier = Modifier
                                                    .clip(CircleShape)
                                                    .background(qingTheme.heroSubtleSurface)
                                                    .padding(horizontal = 8.dp, vertical = 2.dp)
                                            )
                                        }
                                        Text("¥2,480.00", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = qingTheme.heroPrimaryText)
                                        Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                                            Text("收入 ¥8,500.00", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                            Text("结余 ¥6,020.00", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                        }
                                    }
                                }
                            } else {
                                Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surface) {
                                    Column(modifier = Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                            Text("本月支出", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                            Text(
                                                "筛选",
                                                fontSize = 11.sp,
                                                color = qingTheme.accent,
                                                modifier = Modifier
                                                    .clip(CircleShape)
                                                    .background(qingTheme.accent.copy(alpha = 0.14f))
                                                    .padding(horizontal = 8.dp, vertical = 2.dp)
                                            )
                                        }
                                        Text("¥2,480.00", fontSize = 26.sp, fontWeight = FontWeight.Bold)
                                        Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                                            Text("收入 ¥8,500.00", fontSize = 12.sp, color = PositiveGreen, fontWeight = FontWeight.Medium)
                                            Text("结余 ¥6,020.00", fontSize = 12.sp, fontWeight = FontWeight.Medium)
                                        }
                                    }
                                }
                            }

                            if (rippleProgress.value > 0f && rippleProgress.value < 1f) {
                                Canvas(modifier = Modifier.matchParentSize()) {
                                    val radius = size.maxDimension * 1.15f * rippleProgress.value
                                    drawCircle(
                                        color = rippleColor.copy(alpha = (1f - rippleProgress.value) * 0.42f),
                                        radius = radius,
                                        center = center
                                    )
                                }
                            }
                        }

                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(qingTheme.buttonColor)
                                    .padding(horizontal = 12.dp, vertical = 6.dp)
                            ) {
                                Text("主按钮效果", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = qingTheme.onButtonColor)
                            }
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (isImmersive) qingTheme.buttonColor.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant)
                                    .padding(horizontal = 10.dp, vertical = 6.dp)
                            ) {
                                Text("#标签胶囊", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = qingTheme.accent)
                            }
                            Spacer(Modifier.weight(1f))
                            Text("${repo.themeStyle.title} · ${effectiveColor.title}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }

                // Appearance Mode
                item {
                    SectionLabel("外观模式")
                    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(12.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(MaterialTheme.colorScheme.surfaceVariant)
                                .padding(3.dp)
                        ) {
                            AppearanceMode.entries.forEach { mode ->
                                val sel = repo.appearanceMode == mode
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(if (sel) MaterialTheme.colorScheme.surface else Color.Transparent)
                                        .clickable {
                                            if (repo.appearanceMode != mode) {
                                                triggerPreviewWave(qingTheme.buttonColor)
                                                repo.updateAppearance(mode)
                                            }
                                        }
                                        .padding(vertical = 8.dp),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(mode.title, fontSize = 13.sp, fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal)
                                }
                            }
                        }
                    }
                }

                // Theme Style Switcher
                item {
                    SectionLabel("主题风格")
                    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                        Column {
                            ThemeStyle.entries.forEachIndexed { idx, style ->
                                val sel = repo.themeStyle == style
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable {
                                            if (repo.themeStyle != style) {
                                                val target = ThemeColorOption.resolved(repo.themeColor, style)
                                                triggerPreviewWave(target.buttonColor(qingTheme.isDark))
                                                repo.updateThemeStyle(style)
                                            }
                                        }
                                        .padding(horizontal = 14.dp, vertical = 12.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(38.dp)
                                            .clip(RoundedCornerShape(10.dp))
                                            .background(if (style == ThemeStyle.IMMERSIVE) qingTheme.buttonColor else MaterialTheme.colorScheme.surfaceVariant),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(
                                            imageVector = if (style == ThemeStyle.IMMERSIVE) Icons.Rounded.AutoAwesome else Icons.Rounded.Layers,
                                            contentDescription = null,
                                            tint = if (style == ThemeStyle.IMMERSIVE) qingTheme.onButtonColor else qingTheme.accent,
                                            modifier = Modifier.size(18.dp)
                                        )
                                    }
                                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                            Text(style.title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                            Text(
                                                text = if (style == ThemeStyle.IMMERSIVE) "7 色可选" else "4 色精选",
                                                fontSize = 10.sp,
                                                fontWeight = FontWeight.Medium,
                                                color = qingTheme.accent,
                                                modifier = Modifier
                                                    .clip(CircleShape)
                                                    .background(qingTheme.accent.copy(alpha = 0.13f))
                                                    .padding(horizontal = 6.dp, vertical = 1.dp)
                                            )
                                        }
                                        Text(style.subtitle, fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    Icon(
                                        imageVector = if (sel) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                                        contentDescription = null,
                                        tint = if (sel) qingTheme.accent else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.45f),
                                        modifier = Modifier.size(22.dp)
                                    )
                                }
                                if (idx < ThemeStyle.entries.lastIndex) {
                                    HorizontalDivider(modifier = Modifier.padding(start = 64.dp), color = MaterialTheme.colorScheme.outlineVariant)
                                }
                            }
                        }
                    }
                }

                // Color Palette (7 colors in 4-col grid for Immersive, 4 colors in 1 row for Classic)
                item {
                    SectionLabel(if (isImmersive) "沉浸主题色（7 套）" else "经典纯色（4 套）")
                    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            availableColors.chunked(4).forEach { rowItems ->
                                Row(modifier = Modifier.fillMaxWidth()) {
                                    rowItems.forEach { opt ->
                                        val sel = effectiveColor == opt
                                        Column(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clickable {
                                                    if (repo.themeColor != opt) {
                                                        triggerPreviewWave(opt.buttonColor(qingTheme.isDark))
                                                        repo.updateThemeColor(opt)
                                                    }
                                                },
                                            horizontalAlignment = Alignment.CenterHorizontally,
                                            verticalArrangement = Arrangement.spacedBy(5.dp)
                                        ) {
                                            Box(
                                                modifier = Modifier
                                                    .size(44.dp)
                                                    .then(
                                                        if (sel) Modifier.border(2.2.dp, opt.color(qingTheme.isDark), CircleShape) else Modifier
                                                    ),
                                                contentAlignment = Alignment.Center
                                            ) {
                                                Box(
                                                    modifier = Modifier
                                                        .size(34.dp)
                                                        .clip(CircleShape)
                                                        .background(opt.swatchColor),
                                                    contentAlignment = Alignment.Center
                                                ) {
                                                    if (sel) Icon(Icons.Rounded.Check, contentDescription = null, tint = opt.onButtonColor, modifier = Modifier.size(16.dp))
                                                }
                                            }
                                            Text(
                                                opt.title,
                                                fontSize = 11.sp,
                                                fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal,
                                                color = if (sel) opt.color(qingTheme.isDark) else MaterialTheme.colorScheme.onSurfaceVariant
                                            )
                                        }
                                    }
                                    repeat(4 - rowItems.size) { Spacer(Modifier.weight(1f)) }
                                }
                            }
                            Text(
                                text = if (isImmersive) "沉浸换肤会同步更改明细/资产/统计顶部渐变总览卡、全站按钮以及页面柔和背景底色。"
                                else "经典纯色延续 v1.4.0 极简纯白/深灰卡片与系统净底色，仅在图标、按钮和关键选中态以强调色点缀。",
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

@Composable
fun BudgetEditorDialog(
    repo: LedgerRepository,
    onDismiss: () -> Unit
) {
    var text by remember { mutableStateOf(if (repo.monthlyBudget > 0) Formatters.plainAmount(repo.monthlyBudget) else "") }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("设置月度预算") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it },
                    label = { Text("月度总预算（0 或留空为关闭）") },
                    prefix = { Text("¥") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.fillMaxWidth()
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf(2000, 3000, 5000, 8000).forEach { v ->
                        OutlinedButton(
                            onClick = { text = "$v" },
                            contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp),
                            modifier = Modifier.weight(1f)
                        ) { Text("¥$v", fontSize = 11.sp) }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = {
                repo.setBudget(text.trim().toDoubleOrNull() ?: 0.0)
                onDismiss()
            }) { Text("保存") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("取消") } }
    )
}

@Composable
private fun DataBackupDialog(
    repo: LedgerRepository,
    onDismiss: () -> Unit,
    onExportCsv: () -> Unit,
    onExportJson: () -> Unit,
    onImportJson: () -> Unit,
    onImportExternalBill: () -> Unit
) {
    var showClearConfirm by remember { mutableStateOf(false) }
    val lastText = repo.lastBackupMillis?.let {
        val days = repo.daysSinceLastBackup() ?: 0
        val d = Formatters.fullDate(it)
        if (days == 0) "今天已备份（$d）" else "$d（已过去 $days 天）"
    } ?: "尚未导出过 JSON 备份"

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("数据与备份") },
        text = {
            Column(modifier = Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("上次备份：$lastText", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text("导出的 JSON 备份文件与 iOS 版轻记账完全互通，可直接互相导入合并。", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)

                Button(onClick = onImportExternalBill, modifier = Modifier.fillMaxWidth()) {
                    Text("导入微信 / 支付宝官方账单（.xlsx/.csv）", fontSize = 12.sp)
                }
                OutlinedButton(onClick = onExportJson, modifier = Modifier.fillMaxWidth()) {
                    Text("导出 JSON 完整备份（iOS/安卓互通）", fontSize = 13.sp)
                }
                OutlinedButton(onClick = onImportJson, modifier = Modifier.fillMaxWidth()) {
                    Text("从 JSON 备份恢复（合并/覆盖）", fontSize = 13.sp)
                }
                OutlinedButton(onClick = onExportCsv, modifier = Modifier.fillMaxWidth()) {
                    Text("导出 CSV 表格（Excel 打开）", fontSize = 13.sp)
                }

                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                Text("定期备份提醒", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    BackupReminderInterval.entries.forEach { iv ->
                        val sel = repo.backupReminderDays == iv.days
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(8.dp))
                                .background(if (sel) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant)
                                .clickable { repo.updateBackupReminderDays(iv.days) }
                                .padding(vertical = 6.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(iv.title, fontSize = 11.sp, color = if (sel) Color.White else MaterialTheme.colorScheme.onSurface)
                        }
                    }
                }

                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("累计账单：${repo.transactions.size} 笔", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text("资金账户：${repo.accounts.size} 个", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (repo.transactions.isNotEmpty()) {
                    TextButton(onClick = { showClearConfirm = true }) {
                        Text("清空所有账单记录", color = DangerRed, fontSize = 13.sp)
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("完成") } }
    )

    if (showClearConfirm) {
        AlertDialog(
            onDismissRequest = { showClearConfirm = false },
            title = { Text("确认清空所有账单？") },
            text = { Text("将删除全部 ${repo.transactions.size} 笔记录且无法恢复，建议先导出 JSON 备份。") },
            confirmButton = {
                TextButton(onClick = {
                    repo.clearAllTransactions()
                    showClearConfirm = false
                }) { Text("确认清空", color = DangerRed) }
            },
            dismissButton = { TextButton(onClick = { showClearConfirm = false }) { Text("取消") } }
        )
    }
}

@Composable
private fun RecurringRulesDialog(
    repo: LedgerRepository,
    onDismiss: () -> Unit
) {
    var showAdd by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text("周期固定账单")
                TextButton(onClick = { showAdd = true }) { Text("+ 新增") }
            }
        },
        text = {
            Column(modifier = Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                if (repo.recurringRules.isEmpty()) {
                    Text("暂无周期账单。添加房租、话费、生活费或工资后，到期打开 App 自动入账。", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    repo.recurringRules.forEach { rule ->
                        val cat = repo.categoryFor(rule.categoryId, rule.type)
                        Surface(shape = RoundedCornerShape(12.dp), color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f)) {
                            Column(modifier = Modifier.fillMaxWidth().padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(rule.title.ifBlank { cat.name }, fontSize = 14.sp, fontWeight = FontWeight.Medium)
                                        Text("${rule.scheduleDescription} · ${cat.name}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                    Text(
                                        Formatters.signedCurrency(rule.amount, rule.type),
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (rule.type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                                    )
                                }
                                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                    TextButton(onClick = { repo.triggerRecurringRuleNow(rule.id) }) { Text("立即入账", fontSize = 12.sp) }
                                    TextButton(onClick = { repo.toggleRecurringRule(rule.id) }) { Text(if (rule.isEnabled) "已开启" else "已暂停", fontSize = 12.sp) }
                                    Spacer(Modifier.weight(1f))
                                    TextButton(onClick = { repo.deleteRecurringRule(rule.id) }) { Text("删除", fontSize = 12.sp, color = DangerRed) }
                                }
                            }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("完成") } }
    )

    if (showAdd) {
        var title by remember { mutableStateOf("") }
        var amountText by remember { mutableStateOf("") }
        var type by remember { mutableStateOf(TransactionType.EXPENSE) }
        var dayText by remember { mutableStateOf("1") }
        AlertDialog(
            onDismissRequest = { showAdd = false },
            title = { Text("新增每月固定账单") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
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
                    OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("名称（如：房租、生活费、工资）") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = amountText, onValueChange = { amountText = it }, label = { Text("金额") }, prefix = { Text("¥") }, singleLine = true, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal), modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = dayText, onValueChange = { dayText = it }, label = { Text("每月几号入账（1-28）") }, singleLine = true, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), modifier = Modifier.fillMaxWidth())
                }
            },
            confirmButton = {
                val amt = amountText.trim().toDoubleOrNull() ?: 0.0
                TextButton(enabled = amt > 0, onClick = {
                    val day = (dayText.trim().toIntOrNull() ?: 1).coerceIn(1, 28)
                    val catId = if (type == TransactionType.EXPENSE) "exp_home" else "inc_salary"
                    repo.addRecurringRule(
                        RecurringRule(
                            title = title.trim(),
                            amount = roundMoney(amt),
                            type = type,
                            categoryId = catId,
                            frequency = RecurringFrequency.MONTHLY,
                            dayOfPeriod = day
                        )
                    )
                    showAdd = false
                }) { Text("保存") }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("取消") } }
        )
    }
}
