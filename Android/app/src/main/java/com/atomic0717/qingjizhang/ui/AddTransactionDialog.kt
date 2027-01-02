package com.atomic0717.qingjizhang.ui

import android.app.DatePickerDialog
import android.graphics.Bitmap
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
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
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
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
    duplicateFrom: Transaction? = null,
    initialDate: LocalDate? = null,
    initialType: TransactionType? = null,
    initialCategoryId: String? = null,
    initialAccountId: String? = null,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val accent = MaterialTheme.colorScheme.primary

    val liveEditing = remember(editingTransaction, repo.transactions) {
        editingTransaction?.let { ed -> repo.transactions.firstOrNull { it.id == ed.id } ?: ed }
    }
    val seedTx = liveEditing ?: duplicateFrom

    var type by remember { mutableStateOf(seedTx?.type ?: initialType ?: TransactionType.EXPENSE) }
    var selectedCategoryId by remember {
        mutableStateOf(
            seedTx?.categoryId
                ?: initialCategoryId
                ?: repo.visibleCategories(type).firstOrNull()?.id
                ?: "exp_food"
        )
    }
    var selectedAccountId by remember { mutableStateOf(seedTx?.accountId ?: initialAccountId) }
    var expression by remember {
        mutableStateOf(if (seedTx != null) Formatters.plainAmount(seedTx.amount) else "0")
    }
    var note by remember { mutableStateOf(seedTx?.note.orEmpty()) }
    var selectedDate by remember {
        mutableStateOf(
            when {
                liveEditing != null -> Formatters.localDate(liveEditing.dateMillis)
                duplicateFrom != null -> LocalDate.now()
                initialDate != null -> initialDate
                else -> LocalDate.now()
            }
        )
    }
    var tags by remember { mutableStateOf(seedTx?.tags ?: emptyList()) }
    var showTagBar by remember { mutableStateOf(!tags.isEmpty()) }
    var newTagInput by remember { mutableStateOf("") }

    var receiptName by remember { mutableStateOf(liveEditing?.receiptImageName) }
    var showReceiptViewer by remember { mutableStateOf(false) }

    var accountMenuOpen by remember { mutableStateOf(false) }
    var candidateMenuOpen by remember { mutableStateOf(false) }
    var ocrCandidateNotes by remember { mutableStateOf<List<String>>(emptyList()) }
    var showDeleteConfirm by remember { mutableStateOf(false) }
    var showRefundDialog by remember { mutableStateOf(false) }
    var ocrBanner by remember {
        mutableStateOf(if (duplicateFrom != null) "已复用历史账单，核对后直接点「保存」" else null)
    }

    val receiptPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            val saved = repo.saveCompressedReceipt(uri)
            if (saved != null) {
                receiptName = saved
            }
        }
    }

    val receiptBitmap = remember(receiptName) {
        repo.loadReceiptBitmap(receiptName)
    }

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
    val suggestedTags = remember(repo.transactions, tags) {
        repo.allTags.filter { it !in tags }.take(8)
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
                    .fillMaxHeight(0.94f)
                    .clickable(enabled = false) {},
                shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
                color = MaterialTheme.colorScheme.surface
            ) {
                Column(modifier = Modifier.fillMaxSize()) {
                    // Top Bar
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        TextButton(onClick = onDismiss) {
                            Text("取消")
                        }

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

                        if (liveEditing != null) {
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
                                // Keep note blank by default; expose recognized candidates via picker button
                                note = draft.note
                                ocrCandidateNotes = draft.candidateNotes
                                ocrBanner = draft.summary
                            }) {
                                Icon(Icons.Rounded.ContentPasteSearch, contentDescription = "剪贴板识别记账", tint = accent)
                            }
                        }
                    }

                    // Optional clipboard / duplicate banner
                    if (ocrBanner != null) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(accent.copy(alpha = 0.12f))
                                .padding(horizontal = 14.dp, vertical = 7.dp),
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
                                modifier = Modifier.size(16.dp).clickable { ocrBanner = null }
                            )
                        }
                    }

                    // Refund / Reimbursement bar when editing an expense
                    if (liveEditing != null && liveEditing.type == TransactionType.EXPENSE) {
                        val hasRef = liveEditing.hasRefund
                        val badgeColor = if (hasRef) PositiveGreen else WarnOrange
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.45f))
                                .padding(horizontal = 14.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.Undo, contentDescription = null, tint = badgeColor, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = if (hasRef) {
                                    "已退 ${Formatters.currency(liveEditing.effectiveRefunded)} · 净支出 ${Formatters.currency(liveEditing.netAmount)}"
                                } else {
                                    "网购退货或垫付报销？可记录退款冲抵"
                                },
                                fontSize = 12.sp,
                                color = if (hasRef) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.weight(1f)
                            )
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(badgeColor.copy(alpha = 0.16f))
                                    .clickable { showRefundDialog = true }
                                    .padding(horizontal = 10.dp, vertical = 4.dp)
                            ) {
                                Text(
                                    text = if (hasRef) "修改退款" else "退款/报销",
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = badgeColor
                                )
                            }
                        }
                    }

                    // Amount Header
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            modifier = Modifier
                                .size(42.dp)
                                .clip(CircleShape)
                                .background(activeCategory.color.copy(alpha = 0.15f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = iconVectorFor(activeCategory.icon),
                                contentDescription = null,
                                tint = activeCategory.color,
                                modifier = Modifier.size(21.dp)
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
                        Text("¥", fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Spacer(Modifier.width(2.dp))
                        Text(
                            text = expression,
                            fontSize = 31.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            color = if (type == TransactionType.INCOME) PositiveGreen else MaterialTheme.colorScheme.onSurface
                        )
                    }

                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)

                    // Category Grid
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .verticalScroll(rememberScrollState())
                            .padding(horizontal = 12.dp, vertical = 8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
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
                                            .padding(vertical = 3.dp),
                                        horizontalAlignment = Alignment.CenterHorizontally
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(42.dp)
                                                .clip(CircleShape)
                                                .background(if (sel) cat.color else MaterialTheme.colorScheme.surfaceVariant),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Icon(
                                                imageVector = iconVectorFor(cat.icon),
                                                contentDescription = cat.name,
                                                tint = if (sel) Color.White else cat.color,
                                                modifier = Modifier.size(19.dp)
                                            )
                                        }
                                        Spacer(Modifier.height(3.dp))
                                        Text(
                                            text = cat.name,
                                            fontSize = 11.sp,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            fontWeight = if (sel) FontWeight.SemiBold else FontWeight.Normal,
                                            color = if (sel) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                                repeat(4 - rowItems.size) { Spacer(Modifier.weight(1f)) }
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
                                .padding(horizontal = 12.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(Icons.Rounded.History, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(14.dp))
                            frequentNotes.forEach { chip ->
                                val active = note == chip
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(if (active) accent.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant)
                                        .clickable { note = chip }
                                        .padding(horizontal = 10.dp, vertical = 4.dp)
                                ) {
                                    Text(chip, fontSize = 11.sp, color = if (active) accent else MaterialTheme.colorScheme.onSurface)
                                }
                            }
                        }
                    }

                    // Inline Tag Bar
                    if (showTagBar || tags.isNotEmpty()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .horizontalScroll(rememberScrollState())
                                .padding(horizontal = 12.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            tags.forEach { t ->
                                Row(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(accent.copy(alpha = 0.16f))
                                        .clickable { tags = tags.filterNot { it == t } }
                                        .padding(horizontal = 9.dp, vertical = 4.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(3.dp)
                                ) {
                                    Text("#$t", fontSize = 11.sp, fontWeight = FontWeight.Medium, color = accent)
                                    Icon(Icons.Rounded.Close, contentDescription = "移除标签", tint = accent, modifier = Modifier.size(12.dp))
                                }
                            }
                            suggestedTags.forEach { sug ->
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(MaterialTheme.colorScheme.surfaceVariant)
                                        .clickable { tags = Transaction.normalizeTags(tags + sug) }
                                        .padding(horizontal = 8.dp, vertical = 4.dp)
                                ) {
                                    Text("+ #$sug", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                            Row(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(MaterialTheme.colorScheme.surfaceVariant)
                                    .padding(horizontal = 8.dp, vertical = 2.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("#", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                androidx.compose.foundation.text.BasicTextField(
                                    value = newTagInput,
                                    onValueChange = { newTagInput = it },
                                    singleLine = true,
                                    textStyle = LocalTextStyle.current.copy(
                                        fontSize = 12.sp,
                                        color = MaterialTheme.colorScheme.onSurface
                                    ),
                                    modifier = Modifier.width(68.dp).padding(horizontal = 3.dp, vertical = 4.dp)
                                )
                                if (newTagInput.isNotBlank()) {
                                    Text(
                                        "添加",
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = accent,
                                        modifier = Modifier.clickable {
                                            tags = Transaction.normalizeTags(tags + newTagInput)
                                            newTagInput = ""
                                        }
                                    )
                                }
                            }
                        }
                    }

                    // Receipt preview strip
                    if (receiptBitmap != null) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 12.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Row(
                                modifier = Modifier.weight(1f).clickable { showReceiptViewer = true },
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Image(
                                    bitmap = receiptBitmap.asImageBitmap(),
                                    contentDescription = "小票缩略图",
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier.size(32.dp).clip(RoundedCornerShape(6.dp))
                                )
                                Text("已附小票图 · 点击查看大图", fontSize = 12.sp)
                            }
                            IconButton(
                                onClick = { receiptName = null },
                                modifier = Modifier.size(28.dp)
                            ) {
                                Icon(Icons.Rounded.Close, contentDescription = "移除小票", modifier = Modifier.size(16.dp))
                            }
                        }
                    }

                    // Metadata pills + Note field
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(7.dp)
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
                                    .padding(horizontal = 10.dp, vertical = 6.dp)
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
                                            .padding(horizontal = 10.dp, vertical = 6.dp)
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
                                            onClick = { selectedAccountId = null; accountMenuOpen = false }
                                        )
                                        repo.accounts.forEach { acc ->
                                            DropdownMenuItem(
                                                text = { Text(acc.name) },
                                                onClick = { selectedAccountId = acc.id; accountMenuOpen = false }
                                            )
                                        }
                                    }
                                }
                            }

                            val tagActive = showTagBar || tags.isNotEmpty()
                            val qingTheme = LocalQingTheme.current
                            val btnColor = qingTheme.buttonColor
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (tagActive) (if (qingTheme.isImmersive) btnColor else accent.copy(alpha = 0.15f)) else MaterialTheme.colorScheme.surfaceVariant)
                                    .clickable { showTagBar = !showTagBar }
                                    .padding(horizontal = 10.dp, vertical = 6.dp)
                            ) {
                                Text(
                                    text = if (tags.isEmpty()) "#标签" else "#标签(${tags.size})",
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = if (tagActive) (if (qingTheme.isImmersive) qingTheme.onButtonColor else accent) else MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }

                            val hasImg = receiptBitmap != null
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (hasImg) (if (qingTheme.isImmersive) btnColor else accent.copy(alpha = 0.15f)) else MaterialTheme.colorScheme.surfaceVariant)
                                    .clickable { receiptPicker.launch("image/*") }
                                    .padding(horizontal = 10.dp, vertical = 6.dp)
                            ) {
                                Text(
                                    text = if (hasImg) "已附小票" else "小票图",
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = if (hasImg) (if (qingTheme.isImmersive) qingTheme.onButtonColor else accent) else MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            OutlinedTextField(
                                value = note,
                                onValueChange = { note = it },
                                placeholder = { Text("备注（选填）", fontSize = 13.sp) },
                                singleLine = true,
                                textStyle = LocalTextStyle.current.copy(fontSize = 13.sp),
                                modifier = Modifier.weight(1f),
                                shape = RoundedCornerShape(12.dp)
                            )

                            if (ocrCandidateNotes.isNotEmpty()) {
                                val candTheme = LocalQingTheme.current
                                Box {
                                    Row(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(candTheme.buttonColor)
                                            .clickable { candidateMenuOpen = true }
                                            .padding(horizontal = 11.dp, vertical = 14.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                                    ) {
                                        Icon(
                                            Icons.Rounded.AutoAwesome,
                                            contentDescription = "识别候选",
                                            tint = candTheme.onButtonColor,
                                            modifier = Modifier.size(14.dp)
                                        )
                                        Text(
                                            "候选",
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = candTheme.onButtonColor
                                        )
                                    }
                                    DropdownMenu(
                                        expanded = candidateMenuOpen,
                                        onDismissRequest = { candidateMenuOpen = false }
                                    ) {
                                        ocrCandidateNotes.forEach { cand ->
                                            DropdownMenuItem(
                                                text = { Text(cand, fontSize = 13.sp) },
                                                onClick = {
                                                    note = cand
                                                    candidateMenuOpen = false
                                                }
                                            )
                                        }
                                        if (note.isNotEmpty()) {
                                            HorizontalDivider()
                                            DropdownMenuItem(
                                                text = { Text("清空备注", fontSize = 13.sp, color = DangerRed) },
                                                onClick = {
                                                    note = ""
                                                    candidateMenuOpen = false
                                                }
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Custom Calculator Keypad
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(MaterialTheme.colorScheme.background)
                            .padding(horizontal = 10.dp, vertical = 7.dp),
                        verticalArrangement = Arrangement.spacedBy(7.dp)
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
                                horizontalArrangement = Arrangement.spacedBy(7.dp)
                            ) {
                                r.forEach { key ->
                                    val isSave = key == "SAVE"
                                    val isAction = key in listOf("BS", "+", "-", "C")
                                    val saveBg = LocalQingTheme.current.buttonColor
                                    val bg = when {
                                        isSave -> if (pendingOp || canSave) saveBg else saveBg.copy(alpha = 0.4f)
                                        isAction -> MaterialTheme.colorScheme.surfaceVariant
                                        else -> MaterialTheme.colorScheme.surface
                                    }
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(45.dp)
                                            .clip(RoundedCornerShape(11.dp))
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
                                                            val finalTags = if (newTagInput.isNotBlank()) {
                                                                Transaction.normalizeTags(tags + newTagInput)
                                                            } else tags
                                                            val nowTime = if (liveEditing != null) {
                                                                Instant.ofEpochMilli(liveEditing.dateMillis)
                                                                    .atZone(ZoneId.systemDefault()).toLocalTime()
                                                            } else {
                                                                LocalTime.now()
                                                            }
                                                            val ts = selectedDate.atTime(nowTime)
                                                                .atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
                                                            val rounded = roundMoney(evaluated)
                                                            if (liveEditing != null) {
                                                                repo.updateTransaction(
                                                                    liveEditing.copy(
                                                                        amount = rounded,
                                                                        type = type,
                                                                        categoryId = selectedCategoryId,
                                                                        accountId = selectedAccountId,
                                                                        note = note.trim(),
                                                                        dateMillis = ts,
                                                                        tags = finalTags,
                                                                        receiptImageName = receiptName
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
                                                                        dateMillis = ts,
                                                                        tags = finalTags,
                                                                        receiptImageName = receiptName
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
                                            Icon(Icons.Rounded.Backspace, contentDescription = "退格", modifier = Modifier.size(19.dp))
                                        } else {
                                            Text(
                                                text = when (key) {
                                                    "C" -> "清零"
                                                    "SAVE" -> if (pendingOp) "=" else "保存"
                                                    else -> key
                                                },
                                                fontSize = if (key == "C" || isSave) 15.sp else 19.sp,
                                                fontWeight = if (isSave) FontWeight.SemiBold else FontWeight.Medium,
                                                color = if (isSave) LocalQingTheme.current.onButtonColor else MaterialTheme.colorScheme.onSurface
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

    if (showDeleteConfirm && liveEditing != null) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("删除这条记录？") },
            text = { Text("删除后将无法撤销，关联账户余额会自动回滚。") },
            confirmButton = {
                TextButton(onClick = {
                    repo.deleteTransaction(liveEditing.id)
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

    if (showRefundDialog && liveEditing != null) {
        RefundTransactionDialog(
            repo = repo,
            transaction = liveEditing,
            onDismiss = { showRefundDialog = false }
        )
    }

    if (showReceiptViewer && receiptBitmap != null) {
        ReceiptViewerDialog(
            bitmap = receiptBitmap,
            onDismiss = { showReceiptViewer = false }
        )
    }
}

@Composable
fun RefundTransactionDialog(
    repo: LedgerRepository,
    transaction: Transaction,
    onDismiss: () -> Unit
) {
    var refundText by remember {
        mutableStateOf(
            if (transaction.hasRefund) Formatters.plainAmount(transaction.effectiveRefunded)
            else Formatters.plainAmount(transaction.amount)
        )
    }
    var selectedAccId by remember {
        mutableStateOf(transaction.refundAccountId ?: transaction.accountId)
    }
    var accMenuExpanded by remember { mutableStateOf(false) }

    val parsed = (refundText.trim().toDoubleOrNull() ?: 0.0).coerceIn(0.0, transaction.amount)

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("退款 / 报销冲抵") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(
                    "原支出：${Formatters.currency(transaction.amount)} · 冲抵后净支出：${Formatters.currency((transaction.amount - parsed).coerceAtLeast(0.0))}",
                    fontSize = 12.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                OutlinedTextField(
                    value = refundText,
                    onValueChange = { refundText = it },
                    label = { Text("退款/报销金额（填 0 清除退款）") },
                    prefix = { Text("¥") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.fillMaxWidth()
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    OutlinedButton(
                        onClick = { refundText = Formatters.plainAmount(transaction.amount) },
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp),
                        modifier = Modifier.weight(1f)
                    ) { Text("全额退款", fontSize = 11.sp) }
                    OutlinedButton(
                        onClick = { refundText = Formatters.plainAmount(roundMoney(transaction.amount / 2.0)) },
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp),
                        modifier = Modifier.weight(1f)
                    ) { Text("一半 AA", fontSize = 11.sp) }
                    if (transaction.hasRefund) {
                        OutlinedButton(
                            onClick = { refundText = "0" },
                            contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp),
                            modifier = Modifier.weight(1f)
                        ) { Text("清除", fontSize = 11.sp, color = DangerRed) }
                    }
                }
                if (repo.accounts.isNotEmpty()) {
                    val accName = repo.accountFor(selectedAccId)?.name ?: "不计入账户"
                    Box {
                        OutlinedButton(
                            onClick = { accMenuExpanded = true },
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Text("退回账户：$accName", fontSize = 13.sp)
                        }
                        DropdownMenu(
                            expanded = accMenuExpanded,
                            onDismissRequest = { accMenuExpanded = false }
                        ) {
                            DropdownMenuItem(
                                text = { Text("不计入账户") },
                                onClick = { selectedAccId = null; accMenuExpanded = false }
                            )
                            repo.accounts.forEach { acc ->
                                DropdownMenuItem(
                                    text = { Text(acc.name) },
                                    onClick = { selectedAccId = acc.id; accMenuExpanded = false }
                                )
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = {
                repo.recordRefund(transaction.id, parsed, selectedAccId)
                onDismiss()
            }) { Text("确认") }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("取消") }
        }
    )
}

@Composable
fun ReceiptViewerDialog(
    bitmap: Bitmap,
    onDismiss: () -> Unit
) {
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black.copy(alpha = 0.95f))
                .clickable(onClick = onDismiss),
            contentAlignment = Alignment.Center
        ) {
            Image(
                bitmap = bitmap.asImageBitmap(),
                contentDescription = "账单小票大图",
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxSize().padding(16.dp)
            )
            IconButton(
                onClick = onDismiss,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(16.dp)
                    .clip(CircleShape)
                    .background(Color.Black.copy(alpha = 0.55f))
            ) {
                Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = Color.White)
            }
        }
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
