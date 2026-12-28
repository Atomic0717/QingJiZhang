package com.atomic0717.qingjizhang.ui

import android.app.DatePickerDialog
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.atomic0717.qingjizhang.data.*
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId

@Composable
fun AddTransactionDialog(
    repo: LedgerRepository,
    editingTransaction: Transaction? = null,
    initialDate: LocalDate? = null,
    initialType: TransactionType? = null,
    initialCategoryId: String? = null,
    initialAccountId: String? = null,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val accent = MaterialTheme.colorScheme.primary

    var type by remember { mutableStateOf(editingTransaction?.type ?: initialType ?: TransactionType.EXPENSE) }
    var selectedCategoryId by remember {
        mutableStateOf(
            editingTransaction?.categoryId
                ?: initialCategoryId
                ?: repo.visibleCategories(type).firstOrNull()?.id
                ?: "exp_food"
        )
    }
    var selectedAccountId by remember { mutableStateOf(editingTransaction?.accountId ?: initialAccountId) }
    var expression by remember {
        mutableStateOf(if (editingTransaction != null) Formatters.plainAmount(editingTransaction.amount) else "0")
    }
    var note by remember { mutableStateOf(editingTransaction?.note.orEmpty()) }
    var selectedDate by remember {
        mutableStateOf(
            when {
                editingTransaction != null -> Formatters.localDate(editingTransaction.dateMillis)
                initialDate != null -> initialDate
                else -> LocalDate.now()
            }
        )
    }
    var accountMenuOpen by remember { mutableStateOf(false) }
    var showDeleteConfirm by remember { mutableStateOf(false) }
    var ocrBanner by remember { mutableStateOf<String?>(null) }

    val availableCategories = remember(type, repo.categories, selectedCategoryId) {
        val list = repo.visibleCategories(type).toMutableList()
        if (list.none { it.id == selectedCategoryId }) {
            repo.categories.firstOrNull { it.id == selectedCategoryId && it.type == type }?.let { list.add(it) }
        }
        list
    }

    LaunchedEffect(type) {
        val list = repo.visibleCategories(type)
        if (list.none { it.id == selectedCategoryId }) {
            selectedCategoryId = list.firstOrNull()?.id ?: if (type == TransactionType.EXPENSE) "exp_other" else "inc_other"
        }
    }

    val frequentNotes = remember(selectedCategoryId, repo.transactions) {
        repo.frequentNotes(selectedCategoryId, 6)
    }

    val evaluated = remember(expression) { evaluateExpression(expression) }
    val pendingOp = remember(expression) { hasPendingOperator(expression) }
    val canSave = evaluated != null && evaluated > 0.0

    val activeCategory = repo.categoryFor(selectedCategoryId, type)
    val activeAccount = repo.accountFor(selectedAccountId)

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black.copy(alpha = 0.45f))
                .clickable(onClick = onDismiss),
            contentAlignment = Alignment.BottomCenter
        ) {
            Surface(
                modifier = Modifier
                    .fillMaxWidth()
                    .fillMaxHeight(0.92f)
                    .clickable(enabled = false) {},
                shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
                color = MaterialTheme.colorScheme.surface
            ) {
                Column(modifier = Modifier.fillMaxSize()) {
                    // Top Bar
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        TextButton(onClick = onDismiss) {
                            Text("取消")
                        }

                        // Segmented Expense/Income Switch
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(MaterialTheme.colorScheme.surfaceVariant)
                                .padding(3.dp)
                        ) {
                            TransactionType.entries.forEach { item ->
                                val selected = type == item
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(if (selected) MaterialTheme.colorScheme.surface else Color.Transparent)
                                        .clickable { type = item }
                                        .padding(horizontal = 18.dp, vertical = 6.dp)
                                ) {
                                    Text(
                                        text = item.title,
                                        fontSize = 13.sp,
                                        fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
                                        color = if (selected) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                            }
                        }

                        if (editingTransaction != null) {
                            IconButton(onClick = { showDeleteConfirm = true }) {
                                Icon(Icons.Rounded.DeleteOutline, contentDescription = "删除", tint = DangerRed)
                            }
                        } else {
                            IconButton(onClick = {
                                val text = clipboard.getText()?.text.orEmpty()
                                val draft = PaymentTextParser.parse(text, repo.categories, repo.accounts)
                                type = draft.type
                                selectedCategoryId = draft.categoryId
                                selectedAccountId = draft.accountId
                                if (draft.amount != null && draft.amount > 0) {
                                    expression = Formatters.plainAmount(draft.amount)
                                }
                                if (draft.note.isNotEmpty()) note = draft.note
                                ocrBanner = draft.summary
                            }) {
                                Icon(Icons.Rounded.ContentPasteSearch, contentDescription = "剪贴板识别记账", tint = accent)
                            }
                        }
                    }

                    // Optional clipboard/OCR recognition banner
                    if (ocrBanner != null) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(accent.copy(alpha = 0.12f))
                                .padding(horizontal = 14.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = accent, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = ocrBanner.orEmpty(),
                                fontSize = 12.sp,
                                color = MaterialTheme.colorScheme.onSurface,
                                modifier = Modifier.weight(1f)
                            )
                            Icon(
                                Icons.Rounded.Close,
                                contentDescription = "关闭",
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier
                                    .size(16.dp)
                                    .clickable { ocrBanner = null }
                            )
                        }
                    }

                    // Amount Header
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(CircleShape)
                                .background(activeCategory.color.copy(alpha = 0.15f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = iconVectorFor(activeCategory.icon),
                                contentDescription = null,
                                tint = activeCategory.color,
                                modifier = Modifier.size(22.dp)
                            )
                        }
                        Spacer(Modifier.width(10.dp))
                        Column {
                            Text(
                                text = activeCategory.name,
                                fontSize = 14.sp,
                                fontWeight = FontWeight.Medium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                            if (pendingOp && evaluated != null) {
                                Text(
                                    text = "= ¥${Formatters.plainAmount(evaluated)}",
                                    fontSize = 12.sp,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }
                        Spacer(Modifier.weight(1f))
                        Text(
                            text = "¥",
                            fontSize = 18.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Spacer(Modifier.width(2.dp))
                        Text(
                            text = expression,
                            fontSize = 32.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            color = if (type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                        )
                    }

                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)

                    // Category Grid (Scrollable)
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .verticalScroll(rememberScrollState())
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        availableCategories.chunked(4).forEach { rowItems ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                rowItems.forEach { cat ->
                                    val sel = cat.id == selectedCategoryId
                                    Column(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(12.dp))
                                            .clickable { selectedCategoryId = cat.id }
                                            .padding(vertical = 4.dp),
                                        horizontalAlignment = Alignment.CenterHorizontally
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(44.dp)
                                                .clip(CircleShape)
                                                .background(if (sel) cat.color else MaterialTheme.colorScheme.surfaceVariant),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Icon(
                                                imageVector = iconVectorFor(cat.icon),
                                                contentDescription = cat.name,
                                                tint = if (sel) Color.White else cat.color,
                                                modifier = Modifier.size(20.dp)
                                            )
                                        }
                                        Spacer(Modifier.height(4.dp))
                                        Text(
                                            text = cat.name,
                                            fontSize = 12.sp,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal,
                                            color = if (sel) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                                repeat(4 - rowItems.size) {
                                    Spacer(Modifier.weight(1f))
                                }
                            }
                        }
                    }

                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)

                    // Frequent note chips
                    if (frequentNotes.isNotEmpty()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .horizontalScroll(rememberScrollState())
                                .padding(horizontal = 12.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(
                                Icons.Rounded.History,
                                contentDescription = null,
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.size(15.dp)
                            )
                            frequentNotes.forEach { chip ->
                                val active = note == chip
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(if (active) accent.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant)
                                        .clickable { note = chip }
                                        .padding(horizontal = 10.dp, vertical = 4.dp)
                                ) {
                                    Text(
                                        text = chip,
                                        fontSize = 12.sp,
                                        color = if (active) accent else MaterialTheme.colorScheme.onSurface
                                    )
                                }
                            }
                        }
                    }

                    // Date + Account + Note Bar
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        val today = LocalDate.now()
                        val dateText = when (selectedDate) {
                            today -> "今天"
                            today.minusDays(1) -> "昨天"
                            else -> "${selectedDate.monthValue}月${selectedDate.dayOfMonth}日"
                        }
                        Box(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(MaterialTheme.colorScheme.surfaceVariant)
                                .clickable {
                                    DatePickerDialog(
                                        context,
                                        { _, y, m, d -> selectedDate = LocalDate.of(y, m + 1, d) },
                                        selectedDate.year,
                                        selectedDate.monthValue - 1,
                                        selectedDate.dayOfMonth
                                    ).show()
                                }
                                .padding(horizontal = 10.dp, vertical = 8.dp)
                        ) {
                            Text(dateText, fontSize = 12.sp, fontWeight = FontWeight.Medium)
                        }

                        if (repo.accounts.isNotEmpty()) {
                            Box {
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(activeAccount?.color?.copy(alpha = 0.14f) ?: MaterialTheme.colorScheme.surfaceVariant)
                                        .clickable { accountMenuOpen = true }
                                        .padding(horizontal = 10.dp, vertical = 8.dp)
                                ) {
                                    Text(
                                        text = activeAccount?.name ?: "账户",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Medium,
                                        color = activeAccount?.color ?: MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                DropdownMenu(
                                    expanded = accountMenuOpen,
                                    onDismissRequest = { accountMenuOpen = false }
                                ) {
                                    DropdownMenuItem(
                                        text = { Text("不计入账户") },
                                        onClick = {
                                            selectedAccountId = null
                                            accountMenuOpen = false
                                        }
                                    )
                                    repo.accounts.forEach { acc ->
                                        DropdownMenuItem(
                                            text = { Text(acc.name) },
                                            onClick = {
                                                selectedAccountId = acc.id
                                                accountMenuOpen = false
                                            }
                                        )
                                    }
                                }
                            }
                        }

                        OutlinedTextField(
                            value = note,
                            onValueChange = { note = it },
                            placeholder = { Text("备注（选填）", fontSize = 13.sp) },
                            singleLine = true,
                            textStyle = LocalTextStyle.current.copy(fontSize = 13.sp),
                            modifier = Modifier.weight(1f),
                            shape = RoundedCornerShape(12.dp)
                        )
                    }

                    // Custom Calculator Keypad
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(MaterialTheme.colorScheme.background)
                            .padding(horizontal = 10.dp, vertical = 8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        val rows = listOf(
                            listOf("7", "8", "9", "BS"),
                            listOf("4", "5", "6", "+"),
                            listOf("1", "2", "3", "-"),
                            listOf("C", "0", ".", "SAVE")
                        )
                        rows.forEach { r ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                r.forEach { key ->
                                    val isSave = key == "SAVE"
                                    val isAction = key in listOf("BS", "+", "-", "C")
                                    val bg = when {
                                        isSave -> if (pendingOp || canSave) accent else accent.copy(alpha = 0.4f)
                                        isAction -> MaterialTheme.colorScheme.surfaceVariant
                                        else -> MaterialTheme.colorScheme.surface
                                    }
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(48.dp)
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(bg)
                                            .clickable(enabled = !isSave || pendingOp || canSave) {
                                                when (key) {
                                                    "C" -> expression = "0"
                                                    "BS" -> expression = if (expression.length <= 1) "0" else expression.dropLast(1)
                                                    "+", "-" -> expression = appendOperator(expression, key)
                                                    "SAVE" -> {
                                                        if (pendingOp) {
                                                            val res = evaluateExpression(expression) ?: 0.0
                                                            expression = Formatters.plainAmount(res.coerceAtLeast(0.0))
                                                        } else if (canSave && evaluated != null) {
                                                            val nowTime = if (editingTransaction != null) {
                                                                Instant.ofEpochMilli(editingTransaction.dateMillis)
                                                                    .atZone(ZoneId.systemDefault()).toLocalTime()
                                                            } else {
                                                                LocalTime.now()
                                                            }
                                                            val ts = selectedDate.atTime(nowTime)
                                                                .atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
                                                            val rounded = roundMoney(evaluated)
                                                            if (editingTransaction != null) {
                                                                repo.updateTransaction(
                                                                    editingTransaction.copy(
                                                                        amount = rounded,
                                                                        type = type,
                                                                        categoryId = selectedCategoryId,
                                                                        accountId = selectedAccountId,
                                                                        note = note.trim(),
                                                                        dateMillis = ts
                                                                    )
                                                                )
                                                            } else {
                                                                repo.addTransaction(
                                                                    Transaction(
                                                                        amount = rounded,
                                                                        type = type,
                                                                        categoryId = selectedCategoryId,
                                                                        accountId = selectedAccountId,
                                                                        note = note.trim(),
                                                                        dateMillis = ts
                                                                    )
                                                                )
                                                            }
                                                            onDismiss()
                                                        }
                                                    }
                                                    else -> expression = appendDigitOrDot(expression, key)
                                                }
                                            },
                                        contentAlignment = Alignment.Center
                                    ) {
                                        if (key == "BS") {
                                            Icon(Icons.Rounded.Backspace, contentDescription = "退格", modifier = Modifier.size(20.dp))
                                        } else {
                                            Text(
                                                text = when (key) {
                                                    "C" -> "清零"
                                                    "SAVE" -> if (pendingOp) "=" else "保存"
                                                    else -> key
                                                },
                                                fontSize = if (key == "C" || isSave) 15.sp else 20.sp,
                                                fontWeight = if (isSave) FontWeight.SemiBold else FontWeight.Medium,
                                                color = if (isSave) Color.White else MaterialTheme.colorScheme.onSurface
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

    if (showDeleteConfirm && editingTransaction != null) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("删除这条记录？") },
            text = { Text("删除后将无法撤销，关联账户余额会自动回滚。") },
            confirmButton = {
                TextButton(onClick = {
                    repo.deleteTransaction(editingTransaction.id)
                    showDeleteConfirm = false
                    onDismiss()
                }) {
                    Text("删除", color = DangerRed)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) { Text("取消") }
            }
        )
    }
}

private fun currentSegment(expr: String): String =
    expr.takeLastWhile { it != '+' && it != '-' }

private fun hasPendingOperator(expr: String): Boolean {
    val t = expr.trim()
    return t.contains('+') || (t.length > 1 && t.drop(1).contains('-'))
}

private fun appendDigitOrDot(expr: String, token: String): String {
    if (expr.length >= 18) return expr
    val seg = currentSegment(expr)
    if (token == ".") {
        if (seg.contains('.')) return expr
        return if (seg.isEmpty()) "${expr}0." else "$expr."
    }
    if (seg.contains('.') && seg.substringAfter('.').length >= 2) return expr
    return when {
        expr == "0" -> token
        seg == "0" -> expr.dropLast(1) + token
        else -> expr + token
    }
}

private fun appendOperator(expr: String, op: String): String {
    val last = expr.lastOrNull() ?: return expr
    if (last == '+' || last == '-' || last == '.') return expr.dropLast(1) + op
    if (hasPendingOperator(expr)) {
        val evaluated = evaluateExpression(expr) ?: 0.0
        return Formatters.plainAmount(evaluated.coerceAtLeast(0.0)) + op
    }
    return expr + op
}

private fun evaluateExpression(raw: String): Double? {
    var expr = raw.trim()
    while (expr.endsWith('+') || expr.endsWith('-') || expr.endsWith('.')) {
        expr = expr.dropLast(1)
    }
    if (expr.isEmpty()) return 0.0
    var total = 0.0
    var sign = 1.0
    val buf = StringBuilder()
    for (i in expr.indices) {
        val ch = expr[i]
        if ((ch == '+' || ch == '-') && i > 0) {
            val v = buf.toString().toDoubleOrNull() ?: return null
            total += sign * v
            buf.clear()
            sign = if (ch == '+') 1.0 else -1.0
        } else {
            buf.append(ch)
        }
    }
    if (buf.isNotEmpty()) {
        val v = buf.toString().toDoubleOrNull() ?: return null
        total += sign * v
    }
    return roundMoney(total)
}
