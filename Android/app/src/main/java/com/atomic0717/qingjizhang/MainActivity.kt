package com.atomic0717.qingjizhang

import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.PieChart
import androidx.compose.material.icons.rounded.ReceiptLong
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.atomic0717.qingjizhang.data.*
import com.atomic0717.qingjizhang.ui.*
import java.time.LocalDate

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val repo = LedgerRepository(applicationContext)
        setContent {
            QingJiZhangRoot(repo)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun QingJiZhangRoot(repo: LedgerRepository) {
    val context = LocalContext.current
    var currentTab by remember { mutableIntStateOf(0) }

    // Shared modal states
    var showAddDialog by remember { mutableStateOf(false) }
    var editingTx by remember { mutableStateOf<Transaction?>(null) }
    var duplicateTx by remember { mutableStateOf<Transaction?>(null) }
    var addPresetDate by remember { mutableStateOf<LocalDate?>(null) }
    var addPresetType by remember { mutableStateOf<TransactionType?>(null) }
    var addPresetCatId by remember { mutableStateOf<String?>(null) }
    var addPresetAccId by remember { mutableStateOf<String?>(null) }
    var showBudgetDialog by remember { mutableStateOf(false) }
    var showTipsGuide by remember { mutableStateOf(false) }
    var showAppearanceDialog by remember { mutableStateOf(false) }

    // Backup & External Bill Import states
    var pendingImportJson by remember { mutableStateOf<String?>(null) }
    var pendingBillPreview by remember { mutableStateOf<BillImportPreview?>(null) }

    fun queryDisplayName(uri: Uri): String {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) {
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) return c.getString(idx) ?: "bill.csv"
            }
        }
        return uri.lastPathSegment ?: "bill.csv"
    }

    val csvExporter = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.CreateDocument("text/csv")
    ) { uri ->
        if (uri != null) {
            try {
                context.contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(repo.generateCsv().toByteArray(Charsets.UTF_8))
                }
                Toast.makeText(context, "CSV 表格导出成功", Toast.LENGTH_SHORT).show()
            } catch (e: Exception) {
                Toast.makeText(context, "导出失败：${e.localizedMessage}", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val jsonExporter = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) {
            try {
                val json = repo.buildBackupJson(markBackupNow = true)
                context.contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(json.toByteArray(Charsets.UTF_8))
                }
                repo.markBackupCompleted()
                Toast.makeText(context, "JSON 备份导出成功", Toast.LENGTH_SHORT).show()
            } catch (e: Exception) {
                Toast.makeText(context, "导出失败：${e.localizedMessage}", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val jsonImporter = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            try {
                val content = context.contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }
                if (!content.isNullOrBlank()) {
                    pendingImportJson = content
                }
            } catch (e: Exception) {
                Toast.makeText(context, "读取备份失败：${e.localizedMessage}", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val externalBillImporter = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            try {
                val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes != null && bytes.isNotEmpty()) {
                    val filename = queryDisplayName(uri)
                    pendingBillPreview = BillImporter.parse(
                        bytes = bytes,
                        filename = filename,
                        categories = repo.categories,
                        accounts = repo.accounts,
                        existingTransactions = repo.transactions
                    )
                }
            } catch (e: Exception) {
                Toast.makeText(context, "解析失败：${e.message ?: "请确认文件为微信或支付宝官方账单"}", Toast.LENGTH_LONG).show()
            }
        }
    }

    QingJiZhangTheme(
        appearanceMode = repo.appearanceMode,
        themeColor = repo.themeColor,
        themeStyle = repo.themeStyle
    ) {
        val needsBackup = repo.needsBackupReminder()

        Scaffold(
            bottomBar = {
                NavigationBar(
                    containerColor = MaterialTheme.colorScheme.surface
                ) {
                    val tabs = listOf(
                        Triple(0, "明细", Icons.Rounded.ReceiptLong),
                        Triple(1, "资产", Icons.Rounded.AccountBalanceWallet),
                        Triple(2, "统计", Icons.Rounded.PieChart),
                        Triple(3, "设置", Icons.Rounded.Settings)
                    )
                    val navAccent = LocalQingTheme.current.accent
                    tabs.forEach { (index, label, icon) ->
                        NavigationBarItem(
                            selected = currentTab == index,
                            onClick = { currentTab = index },
                            colors = NavigationBarItemDefaults.colors(
                                selectedIconColor = navAccent,
                                selectedTextColor = navAccent,
                                indicatorColor = navAccent.copy(alpha = 0.14f)
                            ),
                            icon = {
                                if (index == 3 && needsBackup) {
                                    BadgedBox(badge = { Badge() }) {
                                        Icon(icon, contentDescription = label)
                                    }
                                } else {
                                    Icon(icon, contentDescription = label)
                                }
                            },
                            label = { Text(label, fontSize = 11.sp) }
                        )
                    }
                }
            }
        ) { innerPadding ->
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(bottom = innerPadding.calculateBottomPadding())
            ) {
                when (currentTab) {
                    0 -> LedgerScreen(
                        repo = repo,
                        onOpenAdd = { presetDate ->
                            editingTx = null
                            duplicateTx = null
                            addPresetDate = presetDate
                            addPresetType = null
                            addPresetCatId = null
                            addPresetAccId = null
                            showAddDialog = true
                        },
                        onEditTransaction = { tx ->
                            editingTx = tx
                            duplicateTx = null
                            showAddDialog = true
                        },
                        onDuplicateTransaction = { tx ->
                            editingTx = null
                            duplicateTx = tx
                            showAddDialog = true
                        },
                        onOpenBudgetEditor = { showBudgetDialog = true }
                    )
                    1 -> AssetsScreen(
                        repo = repo,
                        onQuickAddForAccount = { acc ->
                            editingTx = null
                            duplicateTx = null
                            addPresetDate = null
                            addPresetType = null
                            addPresetCatId = null
                            addPresetAccId = acc.id
                            showAddDialog = true
                        },
                        onEditTransaction = { tx ->
                            editingTx = tx
                            duplicateTx = null
                            showAddDialog = true
                        }
                    )
                    2 -> StatsScreen(
                        repo = repo,
                        onEditTransaction = { tx ->
                            editingTx = tx
                            duplicateTx = null
                            showAddDialog = true
                        },
                        onQuickAddForCategory = { cat ->
                            editingTx = null
                            duplicateTx = null
                            addPresetDate = null
                            addPresetType = cat.type
                            addPresetCatId = cat.id
                            addPresetAccId = null
                            showAddDialog = true
                        }
                    )
                    3 -> SettingsScreen(
                        repo = repo,
                        onOpenBudgetEditor = { showBudgetDialog = true },
                        onOpenTipsGuide = { showTipsGuide = true },
                        onOpenAppearance = { showAppearanceDialog = true },
                        onExportCsv = { csvExporter.launch("轻记账_${Formatters.fileDateTag()}.csv") },
                        onExportJson = { jsonExporter.launch("轻记账备份_${Formatters.fileDateTag()}.json") },
                        onImportJson = { jsonImporter.launch(arrayOf("application/json", "*/*")) },
                        onImportExternalBill = { externalBillImporter.launch(arrayOf("*/*")) }
                    )
                }
            }
        }

        if (showAddDialog) {
            AddTransactionDialog(
                repo = repo,
                editingTransaction = editingTx,
                duplicateFrom = duplicateTx,
                initialDate = addPresetDate,
                initialType = addPresetType,
                initialCategoryId = addPresetCatId,
                initialAccountId = addPresetAccId,
                onDismiss = {
                    showAddDialog = false
                    editingTx = null
                    duplicateTx = null
                }
            )
        }

        if (showBudgetDialog) {
            BudgetEditorDialog(
                repo = repo,
                onDismiss = { showBudgetDialog = false }
            )
        }

        if (showTipsGuide) {
            TipsGuideDialog(onDismiss = { showTipsGuide = false })
        }

        if (showAppearanceDialog) {
            AppearanceThemeDialog(
                repo = repo,
                onDismiss = { showAppearanceDialog = false }
            )
        }

        pendingImportJson?.let { raw ->
            AlertDialog(
                onDismissRequest = { pendingImportJson = null },
                title = { Text("选择恢复方式") },
                text = { Text("合并导入只会添加当前不存在的记录；覆盖恢复将清空现有数据并使用备份文件完全替换。") },
                confirmButton = {
                    TextButton(onClick = {
                        try {
                            val count = repo.importBackupJson(raw, replaceExisting = false)
                            Toast.makeText(context, "已合并导入 $count 笔新记录", Toast.LENGTH_SHORT).show()
                        } catch (_: Exception) {
                            Toast.makeText(context, "备份文件格式无效", Toast.LENGTH_SHORT).show()
                        }
                        pendingImportJson = null
                    }) { Text("合并导入") }
                },
                dismissButton = {
                    TextButton(onClick = {
                        try {
                            val count = repo.importBackupJson(raw, replaceExisting = true)
                            Toast.makeText(context, "已覆盖恢复 $count 笔记录", Toast.LENGTH_SHORT).show()
                        } catch (_: Exception) {
                            Toast.makeText(context, "备份文件格式无效", Toast.LENGTH_SHORT).show()
                        }
                        pendingImportJson = null
                    }) { Text("覆盖恢复", color = DangerRed) }
                }
            )
        }

        pendingBillPreview?.let { preview ->
            var syncBalances by remember(preview) { mutableStateOf(false) }
            AlertDialog(
                onDismissRequest = { pendingBillPreview = null },
                title = { Text("导入确认 · ${preview.source.label}", fontSize = 16.sp) },
                text = {
                    Column(
                        modifier = Modifier.verticalScroll(rememberScrollState()),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text("待导入新账单：${preview.newTransactions.size} 笔", fontWeight = FontWeight.SemiBold)
                        if (preview.duplicateCount > 0) {
                            Text("已自动跳过重复：${preview.duplicateCount} 笔", fontSize = 12.sp, color = WarnOrange)
                        }
                        if (preview.skippedCount > 0) {
                            Text("已忽略不计收支/失败单：${preview.skippedCount} 笔", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text(
                            "本次支出 ${Formatters.currency(preview.totalExpense)} · 收入 ${Formatters.currency(preview.totalIncome)}",
                            fontSize = 12.sp
                        )

                        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text("同步变动对应账户余额", fontSize = 13.sp, fontWeight = FontWeight.Medium)
                                Text("默认关闭，防止导入历史账单打乱当前余额", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Switch(checked = syncBalances, onCheckedChange = { syncBalances = it })
                        }

                        if (preview.newTransactions.isNotEmpty()) {
                            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                            Text("前 ${minOf(6, preview.newTransactions.size)} 笔预览", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            preview.newTransactions.take(6).forEach { tx ->
                                val cat = repo.categoryFor(tx.categoryId, tx.type)
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Text(
                                        "${cat.name} · ${tx.note.ifBlank { Formatters.shortDate(tx.dateMillis) }}",
                                        fontSize = 12.sp,
                                        modifier = Modifier.weight(1f)
                                    )
                                    Text(
                                        Formatters.signedCurrency(tx.amount, tx.type),
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (tx.type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                                    )
                                }
                            }
                        }
                    }
                },
                confirmButton = {
                    TextButton(
                        enabled = preview.newTransactions.isNotEmpty(),
                        onClick = {
                            val count = repo.importExternalTransactions(preview.newTransactions, syncBalances)
                            Toast.makeText(context, "已成功导入 $count 笔${preview.source.label}记录", Toast.LENGTH_SHORT).show()
                            pendingBillPreview = null
                        }
                    ) { Text("确认导入") }
                },
                dismissButton = {
                    TextButton(onClick = { pendingBillPreview = null }) { Text("取消") }
                }
            )
        }
    }
}
