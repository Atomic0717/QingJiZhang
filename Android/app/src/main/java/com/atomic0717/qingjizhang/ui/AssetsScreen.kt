package com.atomic0717.qingjizhang.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.atomic0717.qingjizhang.data.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AssetsScreen(
    repo: LedgerRepository,
    onQuickAddForAccount: (AssetAccount) -> Unit,
    onEditTransaction: (Transaction) -> Unit
) {
    val qingTheme = LocalQingTheme.current
    val accent = qingTheme.accent
    val privacy = repo.privacyMode

    var showAddAccount by remember { mutableStateOf(false) }
    var editingAccount by remember { mutableStateOf<AssetAccount?>(null) }
    var inspectingAccount by remember { mutableStateOf<AssetAccount?>(null) }
    var showTransferDialog by remember { mutableStateOf(false) }
    var deletingAccount by remember { mutableStateOf<AssetAccount?>(null) }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            CenterAlignedTopAppBar(
                colors = TopAppBarDefaults.centerAlignedTopAppBarColors(containerColor = MaterialTheme.colorScheme.background),
                navigationIcon = {
                    if (repo.accounts.size >= 2) {
                        TextButton(onClick = { showTransferDialog = true }) {
                            Icon(Icons.Rounded.SwapHoriz, contentDescription = null, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(2.dp))
                            Text("转账", fontSize = 14.sp)
                        }
                    }
                },
                title = { Text("资产", fontSize = 17.sp, fontWeight = FontWeight.SemiBold) },
                actions = {
                    IconButton(onClick = { repo.togglePrivacyMode() }) {
                        Icon(
                            imageVector = if (privacy) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                            contentDescription = "隐私",
                            tint = accent
                        )
                    }
                    IconButton(onClick = { showAddAccount = true }) {
                        Icon(Icons.Rounded.Add, contentDescription = "新增账户", tint = accent)
                    }
                }
            )
        }
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            contentPadding = PaddingValues(bottom = 24.dp)
        ) {
            // Net Worth Card (Immersive Gradient vs Classic Pure)
            item {
                if (qingTheme.isImmersive) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(18.dp))
                            .background(qingTheme.heroGradient)
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            Column {
                                Text("净资产", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = Formatters.maskedCurrency(repo.netWorth, privacy),
                                    fontSize = 30.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (repo.netWorth >= 0) qingTheme.heroPrimaryText else qingTheme.heroAlertText
                                )
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(28.dp)) {
                                Column {
                                    Text("总资产", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                    Text(
                                        text = Formatters.maskedCurrency(repo.totalPositiveAssets, privacy),
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = qingTheme.heroPrimaryText
                                    )
                                }
                                Column {
                                    Text("总负债", fontSize = 12.sp, color = qingTheme.heroSecondaryText)
                                    Text(
                                        text = Formatters.maskedCurrency(repo.totalLiabilities, privacy),
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (repo.totalLiabilities > 0) qingTheme.heroAlertText else qingTheme.heroSecondaryText
                                    )
                                }
                            }
                        }
                    }
                } else {
                    Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surface) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            Column {
                                Text("净资产", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = Formatters.maskedCurrency(repo.netWorth, privacy),
                                    fontSize = 30.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (repo.netWorth >= 0) MaterialTheme.colorScheme.onSurface else DangerRed
                                )
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(28.dp)) {
                                Column {
                                    Text("总资产", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    Text(
                                        text = Formatters.maskedCurrency(repo.totalPositiveAssets, privacy),
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = PositiveGreen
                                    )
                                }
                                Column {
                                    Text("总负债", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    Text(
                                        text = Formatters.maskedCurrency(repo.totalLiabilities, privacy),
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (repo.totalLiabilities > 0) DangerRed else MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                            }
                        }
                    }
                }
            }

            item {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text("我的账户（${repo.accounts.size}）", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text("点击查流水 / 校准余额", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }

            if (repo.accounts.isEmpty()) {
                item {
                    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                        Column(
                            modifier = Modifier.fillMaxWidth().padding(32.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text("暂无资金账户", fontWeight = FontWeight.SemiBold)
                            Spacer(Modifier.height(4.dp))
                            Text("点右上角「+」添加你的微信、支付宝或银行卡账户", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            } else {
                item {
                    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface) {
                        Column {
                            repo.accounts.forEachIndexed { idx, acc ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { inspectingAccount = acc }
                                        .padding(horizontal = 14.dp, vertical = 12.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(42.dp)
                                            .clip(CircleShape)
                                            .background(acc.color.copy(alpha = 0.15f)),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(iconVectorFor(acc.icon), contentDescription = null, tint = acc.color, modifier = Modifier.size(20.dp))
                                    }
                                    Spacer(Modifier.width(12.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(acc.name, fontSize = 15.sp, fontWeight = FontWeight.Medium)
                                        Text(
                                            text = if (acc.includeInTotal) acc.kind.title else "${acc.kind.title} · 不计入净资产",
                                            fontSize = 12.sp,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                    Column(horizontalAlignment = Alignment.End) {
                                        Text(
                                            text = Formatters.maskedCurrency(acc.balance, privacy),
                                            fontSize = 15.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = if (acc.balance < 0) DangerRed else MaterialTheme.colorScheme.onSurface
                                        )
                                        if (acc.balance < 0 && !privacy) {
                                            Text("待还", fontSize = 11.sp, color = DangerRed)
                                        }
                                    }
                                }
                                if (idx < repo.accounts.lastIndex) {
                                    HorizontalDivider(modifier = Modifier.padding(start = 68.dp), color = MaterialTheme.colorScheme.outlineVariant)
                                }
                            }
                        }
                    }
                }
            }

            if (repo.transfers.isNotEmpty()) {
                item {
                    Text(
                        "最近转账记录",
                        fontSize = 12.sp,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = 4.dp)
                    )
                }
                items(repo.transfers.take(8), key = { it.id }) { tr ->
                    val fromName = repo.accountFor(tr.fromAccountId)?.name ?: "已删除账户"
                    val toName = repo.accountFor(tr.toAccountId)?.name ?: "已删除账户"
                    Surface(shape = RoundedCornerShape(14.dp), color = MaterialTheme.colorScheme.surface) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Box(
                                modifier = Modifier.size(34.dp).clip(CircleShape).background(accent.copy(alpha = 0.14f)),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.SwapHoriz, contentDescription = null, tint = accent, modifier = Modifier.size(18.dp))
                            }
                            Spacer(Modifier.width(10.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text("$fromName → $toName", fontSize = 14.sp, fontWeight = FontWeight.Medium)
                                Text(
                                    "${Formatters.dateTime(tr.dateMillis)}${if (tr.note.isNotEmpty()) " · ${tr.note}" else ""}",
                                    fontSize = 11.sp,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                            Text(Formatters.maskedCurrency(tr.amount, privacy), fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                            IconButton(onClick = { repo.deleteTransfer(tr.id) }, modifier = Modifier.size(32.dp)) {
                                Icon(Icons.Rounded.Undo, contentDescription = "撤销", tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
            }
        }
    }

    if (showAddAccount || editingAccount != null) {
        AccountEditorDialog(
            editing = editingAccount,
            onDismiss = {
                showAddAccount = false
                editingAccount = null
            },
            onSave = { name, kind, icon, colorHex, bal, include ->
                val cur = editingAccount
                if (cur != null) {
                    repo.updateAccount(cur.copy(name = name, kind = kind, icon = icon, colorHex = colorHex, balance = bal, includeInTotal = include))
                } else {
                    repo.addAccount(name, kind, icon, colorHex, bal, include)
                }
                showAddAccount = false
                editingAccount = null
            }
        )
    }

    if (showTransferDialog && repo.accounts.size >= 2) {
        TransferDialog(
            accounts = repo.accounts,
            onDismiss = { showTransferDialog = false },
            onConfirm = { fromId, toId, amount, note ->
                repo.addTransfer(fromId, toId, amount, note)
                showTransferDialog = false
            }
        )
    }

    inspectingAccount?.let { acc ->
        val liveAcc = repo.accountFor(acc.id) ?: acc
        AccountDetailDialog(
            repo = repo,
            account = liveAcc,
            onDismiss = { inspectingAccount = null },
            onEditAccount = {
                inspectingAccount = null
                editingAccount = liveAcc
            },
            onDeleteAccount = {
                inspectingAccount = null
                deletingAccount = liveAcc
            },
            onQuickAdd = {
                inspectingAccount = null
                onQuickAddForAccount(liveAcc)
            },
            onEditTx = {
                inspectingAccount = null
                onEditTransaction(it)
            }
        )
    }

    deletingAccount?.let { acc ->
        AlertDialog(
            onDismissRequest = { deletingAccount = null },
            title = { Text("删除账户「${acc.name}」？") },
            text = { Text("删除后仅移除该账户及其转账记录，历史账单明细会被完整保留。") },
            confirmButton = {
                TextButton(onClick = {
                    repo.deleteAccount(acc.id)
                    deletingAccount = null
                }) { Text("删除", color = DangerRed) }
            },
            dismissButton = {
                TextButton(onClick = { deletingAccount = null }) { Text("取消") }
            }
        )
    }
}

@Composable
private fun AccountDetailDialog(
    repo: LedgerRepository,
    account: AssetAccount,
    onDismiss: () -> Unit,
    onEditAccount: () -> Unit,
    onDeleteAccount: () -> Unit,
    onQuickAdd: () -> Unit,
    onEditTx: (Transaction) -> Unit
) {
    var calibText by remember(account.balance) { mutableStateOf(Formatters.plainAmount(account.balance)) }
    val accTx = remember(repo.transactions, account.id) {
        repo.transactions.filter { it.accountId == account.id }.take(20)
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(iconVectorFor(account.icon), contentDescription = null, tint = account.color)
                Text(account.name, fontWeight = FontWeight.SemiBold)
            }
        },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(
                    text = Formatters.maskedCurrency(account.balance, repo.privacyMode),
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (account.balance < 0) DangerRed else MaterialTheme.colorScheme.onSurface
                )

                // Quick balance calibration
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = calibText,
                        onValueChange = { calibText = it },
                        label = { Text("校准余额（负债填负数）", fontSize = 11.sp) },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f)
                    )
                    Button(onClick = {
                        calibText.trim().toDoubleOrNull()?.let { repo.adjustAccountBalance(account.id, it) }
                    }) {
                        Text("校准", fontSize = 12.sp)
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = onQuickAdd, modifier = Modifier.weight(1f)) {
                        Text("+ 记一笔", fontSize = 12.sp)
                    }
                    OutlinedButton(onClick = onEditAccount, modifier = Modifier.weight(1f)) {
                        Text("编辑账户", fontSize = 12.sp)
                    }
                }

                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                Text("最近关联流水（${accTx.size} 笔）", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (accTx.isEmpty()) {
                    Text("暂无关联流水", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    accTx.forEach { tx ->
                        val cat = repo.categoryFor(tx.categoryId, tx.type)
                        Row(
                            modifier = Modifier.fillMaxWidth().clickable { onEditTx(tx) }.padding(vertical = 4.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(tx.note.ifBlank { cat.name }, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                                Text("${cat.name} · ${Formatters.shortDate(tx.dateMillis)}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text(
                                    Formatters.maskedSignedCurrency(tx.netAmount, tx.type, repo.privacyMode),
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = if (tx.isFullyRefunded) MaterialTheme.colorScheme.onSurfaceVariant else if (tx.type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                                )
                                if (tx.hasRefund) {
                                    Text(
                                        if (repo.privacyMode) "已退款" else "已退 ${Formatters.currency(tx.effectiveRefunded)}",
                                        fontSize = 10.sp,
                                        color = PositiveGreen
                                    )
                                }
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text("完成") }
        },
        dismissButton = {
            TextButton(onClick = onDeleteAccount) { Text("删除账户", color = DangerRed) }
        }
    )
}

@Composable
private fun AccountEditorDialog(
    editing: AssetAccount?,
    onDismiss: () -> Unit,
    onSave: (String, AccountKind, String, String, Double, Boolean) -> Unit
) {
    var name by remember { mutableStateOf(editing?.name.orEmpty()) }
    var kind by remember { mutableStateOf(editing?.kind ?: AccountKind.BANK) }
    var icon by remember { mutableStateOf(editing?.icon ?: "creditcard.fill") }
    var colorHex by remember { mutableStateOf(editing?.colorHex ?: "2563EB") }
    var balanceText by remember {
        mutableStateOf(if (editing != null && editing.balance != 0.0) Formatters.plainAmount(kotlin.math.abs(editing.balance)) else "")
    }
    var isDebt by remember { mutableStateOf((editing?.balance ?: 0.0) < 0) }
    var includeInTotal by remember { mutableStateOf(editing?.includeInTotal ?: true) }
    val btnColor = LocalQingTheme.current.buttonColor
    val onBtnColor = LocalQingTheme.current.onButtonColor

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (editing != null) "编辑资金账户" else "新增资金账户") },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("账户名称（如：招商银行、余额宝、花呗）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                    AccountKind.entries.forEach { item ->
                        val sel = kind == item
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(8.dp))
                                .background(if (sel) btnColor else MaterialTheme.colorScheme.surfaceVariant)
                                .clickable {
                                    kind = item
                                    if (editing == null) {
                                        icon = item.defaultIcon
                                    }
                                }
                                .padding(vertical = 6.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(item.title.take(2), fontSize = 11.sp, color = if (sel) onBtnColor else MaterialTheme.colorScheme.onSurface)
                        }
                    }
                }

                OutlinedTextField(
                    value = balanceText,
                    onValueChange = { balanceText = it },
                    label = { Text(if (isDebt) "当前欠款金额" else "当前余额（默认 0）") },
                    prefix = { Text(if (isDebt) "-¥" else "¥") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.fillMaxWidth()
                )

                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                    Text("计为负债（欠款）", fontSize = 13.sp)
                    Switch(checked = isDebt, onCheckedChange = { isDebt = it })
                }
                Text(
                    "如信用卡、花呗等未还账单可开启，系统将按负数保存并计入总负债。",
                    fontSize = 11.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                    Text("计入总净资产", fontSize = 13.sp)
                    Switch(checked = includeInTotal, onCheckedChange = { includeInTotal = it })
                }

                Text("选择颜色", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Category.selectableColors.chunked(7).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        row.forEach { hex ->
                            Box(
                                modifier = Modifier
                                    .size(28.dp)
                                    .clip(CircleShape)
                                    .background(parseHexColor(hex))
                                    .clickable { colorHex = hex },
                                contentAlignment = Alignment.Center
                            ) {
                                if (colorHex == hex) Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(15.dp))
                            }
                        }
                    }
                }

                Text("选择图标", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                AssetAccount.selectableIcons.chunked(6).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        row.forEach { ic ->
                            val sel = icon == ic
                            Box(
                                modifier = Modifier
                                    .size(36.dp)
                                    .clip(CircleShape)
                                    .background(if (sel) parseHexColor(colorHex) else MaterialTheme.colorScheme.surfaceVariant)
                                    .clickable { icon = ic },
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(iconVectorFor(ic), contentDescription = null, tint = if (sel) Color.White else MaterialTheme.colorScheme.onSurface, modifier = Modifier.size(18.dp))
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                enabled = name.trim().isNotEmpty(),
                onClick = {
                    val num = kotlin.math.abs(balanceText.trim().toDoubleOrNull() ?: 0.0)
                    onSave(name.trim(), kind, icon, colorHex, if (isDebt) -num else num, includeInTotal)
                }
            ) { Text(if (editing != null) "保存" else "添加") }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("取消") }
        }
    )
}

@Composable
private fun TransferDialog(
    accounts: List<AssetAccount>,
    onDismiss: () -> Unit,
    onConfirm: (String, String, Double, String) -> Unit
) {
    var fromId by remember { mutableStateOf(accounts[0].id) }
    var toId by remember { mutableStateOf(accounts[1].id) }
    var amountText by remember { mutableStateOf("") }
    var note by remember { mutableStateOf("") }
    var fromMenu by remember { mutableStateOf(false) }
    var toMenu by remember { mutableStateOf(false) }

    val fromAcc = accounts.firstOrNull { it.id == fromId } ?: accounts[0]
    val toAcc = accounts.firstOrNull { it.id == toId } ?: accounts[1]
    val amount = amountText.trim().toDoubleOrNull() ?: 0.0

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("账户转账") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Box {
                    OutlinedButton(onClick = { fromMenu = true }, modifier = Modifier.fillMaxWidth()) {
                        Text("转出：${fromAcc.name}（${Formatters.currency(fromAcc.balance)}）", fontSize = 13.sp)
                    }
                    DropdownMenu(expanded = fromMenu, onDismissRequest = { fromMenu = false }) {
                        accounts.forEach { acc ->
                            DropdownMenuItem(text = { Text(acc.name) }, onClick = { fromId = acc.id; fromMenu = false })
                        }
                    }
                }
                Box {
                    OutlinedButton(onClick = { toMenu = true }, modifier = Modifier.fillMaxWidth()) {
                        Text("转入：${toAcc.name}（${Formatters.currency(toAcc.balance)}）", fontSize = 13.sp)
                    }
                    DropdownMenu(expanded = toMenu, onDismissRequest = { toMenu = false }) {
                        accounts.forEach { acc ->
                            DropdownMenuItem(text = { Text(acc.name) }, onClick = { toId = acc.id; toMenu = false })
                        }
                    }
                }
                OutlinedTextField(
                    value = amountText,
                    onValueChange = { amountText = it },
                    label = { Text("转账金额") },
                    prefix = { Text("¥") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = note,
                    onValueChange = { note = it },
                    label = { Text("备注（如：提现、还花呗，选填）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        },
        confirmButton = {
            TextButton(
                enabled = fromId != toId && amount > 0,
                onClick = { onConfirm(fromId, toId, amount, note) }
            ) { Text("确认转账") }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("取消") }
        }
    )
}
