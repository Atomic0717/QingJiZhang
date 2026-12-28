package com.atomic0717.qingjizhang

import android.os.Bundle
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.PieChart
import androidx.compose.material.icons.rounded.ReceiptLong
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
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
    var addPresetDate by remember { mutableStateOf<LocalDate?>(null) }
    var addPresetType by remember { mutableStateOf<TransactionType?>(null) }
    var addPresetCatId by remember { mutableStateOf<String?>(null) }
    var addPresetAccId by remember { mutableStateOf<String?>(null) }
    var showBudgetDialog by remember { mutableStateOf(false) }

    // Backup import dialog state
    var pendingImportJson by remember { mutableStateOf<String?>(null) }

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

    QingJiZhangTheme(
        appearanceMode = repo.appearanceMode,
        themeColor = repo.themeColor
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
                    tabs.forEach { (index, label, icon) ->
                        NavigationBarItem(
                            selected = currentTab == index,
                            onClick = { currentTab = index },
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
                            addPresetDate = presetDate
                            addPresetType = null
                            addPresetCatId = null
                            addPresetAccId = null
                            showAddDialog = true
                        },
                        onEditTransaction = { tx ->
                            editingTx = tx
                            showAddDialog = true
                        },
                        onOpenBudgetEditor = { showBudgetDialog = true }
                    )
                    1 -> AssetsScreen(
                        repo = repo,
                        onQuickAddForAccount = { acc ->
                            editingTx = null
                            addPresetDate = null
                            addPresetType = null
                            addPresetCatId = null
                            addPresetAccId = acc.id
                            showAddDialog = true
                        },
                        onEditTransaction = { tx ->
                            editingTx = tx
                            showAddDialog = true
                        }
                    )
                    2 -> StatsScreen(
                        repo = repo,
                        onEditTransaction = { tx ->
                            editingTx = tx
                            showAddDialog = true
                        },
                        onQuickAddForCategory = { cat ->
                            editingTx = null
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
                        onExportCsv = { csvExporter.launch("轻记账_${Formatters.fileDateTag()}.csv") },
                        onExportJson = { jsonExporter.launch("轻记账备份_${Formatters.fileDateTag()}.json") },
                        onImportJson = { jsonImporter.launch(arrayOf("application/json", "*/*")) }
                    )
                }
            }
        }

        if (showAddDialog) {
            AddTransactionDialog(
                repo = repo,
                editingTransaction = editingTx,
                initialDate = addPresetDate,
                initialType = addPresetType,
                initialCategoryId = addPresetCatId,
                initialAccountId = addPresetAccId,
                onDismiss = {
                    showAddDialog = false
                    editingTx = null
                }
            )
        }

        if (showBudgetDialog) {
            BudgetEditorDialog(
                repo = repo,
                onDismiss = { showBudgetDialog = false }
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
    }
}
