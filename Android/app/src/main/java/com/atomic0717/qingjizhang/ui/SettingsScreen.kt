package com.atomic0717.qingjizhang.ui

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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.atomic0717.qingjizhang.data.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    repo: LedgerRepository,
    onOpenBudgetEditor: () -> Unit,
    onOpenTipsGuide: () -> Unit,
    onExportCsv: () -> Unit,
    onExportJson: () -> Unit,
    onImportJson: () -> Unit,
    onImportExternalBill: () -> Unit
) {
    val qingTheme = LocalQingTheme.current
    val accent = qingTheme.accent
    val needsBackup = repo.needsBackupReminder()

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
                        HorizontalDivider(modifier = Modifier.padding(start = 52.dp), color = MaterialTheme.colorScheme.outlineVariant)
                        SettingsRow(
                            icon = Icons.Rounded.Lightbulb,
                            iconTint = accent,
                            title = "使用提示",
                            trailing = "功能说明书",
                            onClick = onOpenTipsGuide
                        )
                    }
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

            // Appearance & 6 Theme Colors
            item {
                SectionLabel("外观与主题")
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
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
                                        .clickable { repo.updateAppearance(mode) }
                                        .padding(vertical = 7.dp),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(mode.title, fontSize = 13.sp, fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal)
                                }
                            }
                        }

                        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("主题色彩", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text("按钮 · 总览卡 · 页面底色联动", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Row(modifier = Modifier.fillMaxWidth()) {
                                ThemeColorOption.entries.forEach { opt ->
                                    val sel = repo.themeColor == opt
                                    Column(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clickable { repo.updateThemeColor(opt) },
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        verticalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(38.dp)
                                                .then(
                                                    if (sel) Modifier.border(2.dp, opt.buttonColor(qingTheme.isDark), CircleShape) else Modifier
                                                ),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Box(
                                                modifier = Modifier
                                                    .size(30.dp)
                                                    .clip(CircleShape)
                                                    .background(opt.swatchColor),
                                                contentAlignment = Alignment.Center
                                            ) {
                                                if (sel) Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                                            }
                                        }
                                        Text(
                                            opt.title,
                                            fontSize = 10.sp,
                                            fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal,
                                            color = if (sel) opt.color(qingTheme.isDark) else MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                            }
                        }
                    }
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
                            Text("轻记账 v1.4.1 (Android)", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
