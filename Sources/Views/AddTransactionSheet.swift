import SwiftUI
import PhotosUI
import UIKit

struct AddTransactionSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue

    let editingTransaction: Transaction?
    let duplicateFrom: Transaction?
    let initialDate: Date?
    let initialDraft: TransactionDraft?
    let initialType: TransactionType?
    let initialCategoryId: String?
    let initialAccountId: String?

    @State private var type: TransactionType = .expense
    @State private var selectedCategoryId: String = "exp_food"
    @State private var selectedAccountId: String? = nil
    @State private var expression: String = "0"
    @State private var note: String = ""
    @State private var date: Date = Date()
    @State private var tags: [String] = []
    @State private var newTagInput: String = ""
    @State private var showTagRow: Bool = false

    // Receipt photo state
    @State private var existingReceiptName: String? = nil
    @State private var pendingReceiptData: Data? = nil
    @State private var removeExistingReceipt: Bool = false
    @State private var receiptPickerItem: PhotosPickerItem?
    @State private var showReceiptViewer: Bool = false

    // Refund & modals
    @State private var showRefundSheet: Bool = false
    @State private var showDatePicker: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var ocrBannerText: String?
    @State private var ocrRawText: String = ""
    @State private var ocrCandidateNotes: [String] = []
    @State private var showRawOCRText: Bool = false
    @State private var pickedPhotoItem: PhotosPickerItem?
    @State private var isScanningImage: Bool = false
    @FocusState private var isNoteFocused: Bool

    init(
        editingTransaction: Transaction? = nil,
        duplicateFrom: Transaction? = nil,
        initialDate: Date? = nil,
        draft: TransactionDraft? = nil,
        initialType: TransactionType? = nil,
        initialCategoryId: String? = nil,
        initialAccountId: String? = nil
    ) {
        self.editingTransaction = editingTransaction
        self.duplicateFrom = duplicateFrom
        self.initialDate = initialDate
        self.initialDraft = draft
        self.initialType = initialType
        self.initialCategoryId = initialCategoryId
        self.initialAccountId = initialAccountId
    }

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var isImmersive: Bool {
        themeStyle == .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var themeAccent: Color {
        currentTheme.color
    }

    private var liveEditingTransaction: Transaction? {
        guard let editing = editingTransaction else { return nil }
        return store.transactions.first(where: { $0.id == editing.id }) ?? editing
    }

    private var availableCategories: [Category] {
        var list = store.visibleCategories(for: type)
        if !list.contains(where: { $0.id == selectedCategoryId }),
           let current = store.categories.first(where: { $0.id == selectedCategoryId && $0.type == type }) {
            list.append(current)
        }
        return list
    }

    private var frequentNotes: [String] {
        store.frequentNotes(for: selectedCategoryId, limit: 6)
    }

    private var suggestedTags: [String] {
        store.allTags.filter { !tags.contains($0) }.prefix(8).map { $0 }
    }

    private var previewReceiptImage: UIImage? {
        if let data = pendingReceiptData {
            return UIImage(data: data)
        }
        if !removeExistingReceipt, let name = existingReceiptName {
            return ReceiptImageStore.loadImage(named: name)
        }
        return nil
    }

    private var evaluatedAmount: Double? {
        evaluateExpression(expression)
    }

    private var hasPendingOperator: Bool {
        let trimmed = expression.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("+") || (trimmed.dropFirst().contains("-"))
    }

    private var canSave: Bool {
        if let value = evaluatedAmount, value > 0 {
            return true
        }
        return false
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let banner = ocrBannerText {
                    ocrReviewBanner(banner)
                }

                // Refund bar when editing an existing expense transaction
                if let tx = liveEditingTransaction, tx.type == .expense {
                    refundBanner(for: tx)
                }

                // Amount display header
                amountHeader
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                Divider()

                // Category grid
                ScrollView {
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(availableCategories) { category in
                            categoryCell(category)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .onTapGesture {
                    isNoteFocused = false
                }

                Divider()

                // Frequent note chips (1-tap fill)
                if !frequentNotes.isEmpty {
                    frequentNotesBar
                        .padding(.top, 7)
                        .background(Color(.secondarySystemGroupedBackground))
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                // Optional inline Tag bar (shown when user toggles #标签 or already has tags)
                if showTagRow || !tags.isEmpty {
                    tagEditorBar
                        .padding(.top, 7)
                        .background(Color(.secondarySystemGroupedBackground))
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                // Receipt thumbnail strip (only when a photo is attached)
                if let receiptImg = previewReceiptImage {
                    receiptPreviewStrip(receiptImg)
                        .padding(.top, 6)
                        .background(Color(.secondarySystemGroupedBackground))
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                // Compact date, account, tags, receipt & note bar
                metadataBar
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color(.secondarySystemGroupedBackground))

                // Custom numeric keypad
                keypadView
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(currentTheme.effectivePageBackground(style: themeStyle))
            }
            .background(Color(.systemBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .principal) {
                    Picker("类型", selection: $type) {
                        ForEach(TransactionType.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if editingTransaction != nil {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(Color.red)
                        }
                    } else if isScanningImage {
                        ProgressView()
                    } else {
                        PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                            Image(systemName: "doc.text.viewfinder")
                                .font(.body.weight(.medium))
                        }
                        .accessibilityLabel("识别支付截图")
                    }
                }
            }
            .sheet(isPresented: $showDatePicker) {
                datePickerSheet
                    .presentationDetents([.height(500), .large])
            }
            .sheet(isPresented: $showRefundSheet) {
                if let tx = liveEditingTransaction {
                    RefundTransactionSheet(transaction: tx)
                        .environmentObject(store)
                        .presentationDetents([.medium])
                }
            }
            .sheet(isPresented: $showReceiptViewer) {
                if let img = previewReceiptImage {
                    ReceiptImageViewerSheet(image: img)
                }
            }
            .alert("删除这条记录？", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    if let tx = editingTransaction {
                        store.deleteTransaction(id: tx.id)
                    }
                    dismiss()
                }
            } message: {
                Text("删除后将无法撤销，关联账户余额会自动回滚。")
            }
            .onAppear {
                if let tx = editingTransaction {
                    type = tx.type
                    selectedCategoryId = tx.categoryId
                    selectedAccountId = tx.accountId
                    expression = Formatters.plainAmount(tx.amount)
                    note = tx.note
                    date = tx.date
                    tags = tx.tags
                    showTagRow = !tx.tags.isEmpty
                    existingReceiptName = tx.receiptImageName
                } else if let dup = duplicateFrom {
                    type = dup.type
                    selectedCategoryId = dup.categoryId
                    selectedAccountId = dup.accountId
                    expression = Formatters.plainAmount(dup.amount)
                    note = dup.note
                    date = Date()
                    tags = dup.tags
                    showTagRow = !dup.tags.isEmpty
                    ocrBannerText = "已复用历史账单，核对后直接点「保存」"
                } else if let draft = initialDraft {
                    applyDraft(draft)
                } else {
                    let targetType = initialType ?? .expense
                    type = targetType
                    if let presetCat = initialCategoryId {
                        selectedCategoryId = presetCat
                    } else {
                        selectedCategoryId = store.visibleCategories(for: targetType).first?.id ?? (targetType == .expense ? "exp_food" : "inc_salary")
                    }
                    if let presetAcc = initialAccountId {
                        selectedAccountId = presetAcc
                    }
                    if let preset = initialDate {
                        date = preset
                    }
                }
            }
            .onChange(of: pickedPhotoItem) { newItem in
                guard let newItem else { return }
                isScanningImage = true
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        let draft = await PaymentScreenshotParser.parse(
                            imageData: data,
                            categories: store.categories,
                            accounts: store.accounts
                        )
                        await MainActor.run {
                            applyDraft(draft)
                            isScanningImage = false
                            pickedPhotoItem = nil
                        }
                    } else {
                        await MainActor.run {
                            isScanningImage = false
                            pickedPhotoItem = nil
                        }
                    }
                }
            }
            .onChange(of: receiptPickerItem) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        await MainActor.run {
                            pendingReceiptData = data
                            removeExistingReceipt = false
                            receiptPickerItem = nil
                        }
                    } else {
                        await MainActor.run {
                            receiptPickerItem = nil
                        }
                    }
                }
            }
            .onChange(of: type) { newType in
                let list = store.visibleCategories(for: newType)
                if !list.contains(where: { $0.id == selectedCategoryId }) {
                    selectedCategoryId = list.first?.id ?? (newType == .expense ? "exp_other" : "inc_other")
                }
            }
        }
    }

    // MARK: - Subviews

    private func applyDraft(_ draft: TransactionDraft) {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            type = draft.type
            selectedCategoryId = draft.categoryId
            selectedAccountId = draft.accountId
            if let amt = draft.amount, amt > 0 {
                expression = Formatters.plainAmount(amt)
            }
            // Per user preference: leave note blank by default; expose recognized candidates via picker button
            note = draft.note
            ocrCandidateNotes = draft.candidateNotes
            if let imgData = draft.receiptImageData {
                pendingReceiptData = imgData
                removeExistingReceipt = false
            }
            ocrBannerText = draft.sourceLabel
            ocrRawText = draft.rawOCRText
            showRawOCRText = false
        }
    }

    private func refundBanner(for tx: Transaction) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.subheadline)
                .foregroundStyle(tx.hasRefund ? Color.green : Color.orange)

            if tx.hasRefund {
                Text("已退款/报销 \(Formatters.currency(tx.effectiveRefunded)) · 净支出 \(Formatters.currency(tx.netAmount))")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .monospacedDigit()
            } else {
                Text("网购退货或垫付报销？可记录退款冲抵")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }

            Spacer()

            Button(tx.hasRefund ? "修改退款" : "退款/报销") {
                showRefundSheet = true
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background((tx.hasRefund ? Color.green : Color.orange).opacity(0.15), in: Capsule())
            .foregroundStyle(tx.hasRefund ? Color.green : Color.orange)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private func ocrReviewBanner(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "doc.text.viewfinder")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(themeAccent)

                Text(message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)

                Spacer()

                if !ocrRawText.isEmpty {
                    Button(showRawOCRText ? "收起原文" : "查看原文") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showRawOCRText.toggle()
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(themeAccent)
                }

                Button {
                    withAnimation {
                        ocrBannerText = nil
                        showRawOCRText = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
            }

            if showRawOCRText && !ocrRawText.isEmpty {
                ScrollView {
                    Text(ocrRawText)
                        .font(.caption2.monospaced())
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 72)
                .padding(8)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(themeAccent.opacity(0.10))
    }

    private var amountHeader: some View {
        let currentCategory = store.category(for: selectedCategoryId, type: type)
        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(currentCategory.color.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: currentCategory.icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(currentCategory.color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(currentCategory.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.secondary)
                if hasPendingOperator, let result = evaluatedAmount {
                    Text("= ¥\(Formatters.plainAmount(result))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Color.secondary)
                }
            }

            Spacer()

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("¥")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.secondary)
                Text(expression)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .numericContentTransition()
                    .animation(.spring(response: 0.22, dampingFraction: 0.82), value: expression)
                    .foregroundStyle(type == .expense ? Color.primary : Color.green)
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
            }
        }
    }

    private func categoryCell(_ category: Category) -> some View {
        let isSelected = selectedCategoryId == category.id
        return Button {
            isNoteFocused = false
            lightHaptic()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                selectedCategoryId = category.id
            }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isSelected ? category.color : Color(.secondarySystemFill))
                        .frame(width: 46, height: 46)
                    Image(systemName: category.icon)
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(isSelected ? Color.white : category.color)
                }
                .scaleEffect(isSelected ? 1.07 : 1.0)
                Text(category.name)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.92))
    }

    private var frequentNotesBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                ForEach(frequentNotes, id: \.self) { chip in
                    let isActive = note == chip
                    Button {
                        lightHaptic()
                        note = chip
                        isNoteFocused = false
                    } label: {
                        Text(chip)
                            .font(.caption.weight(isActive ? .semibold : .regular))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                isActive ? (isImmersive ? currentTheme.buttonColor : themeAccent.opacity(0.16)) : Color(.tertiarySystemFill),
                                in: Capsule()
                            )
                            .foregroundStyle(isActive ? (isImmersive ? currentTheme.onButtonColor : themeAccent) : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private var tagEditorBar: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: 3) {
                            Text("#\(tag)")
                                .font(.caption.weight(.medium))
                            Button {
                                tags.removeAll { $0 == tag }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(isImmersive ? currentTheme.buttonColor : themeAccent.opacity(0.16), in: Capsule())
                        .foregroundStyle(isImmersive ? currentTheme.onButtonColor : themeAccent)
                    }

                    ForEach(suggestedTags, id: \.self) { sug in
                        Button {
                            lightHaptic()
                            tags = Transaction.normalizeTags(tags + [sug])
                        } label: {
                            Text("+ #\(sug)")
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                                .foregroundStyle(Color.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 4) {
                        Text("#")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.secondary)
                        TextField("新建标签", text: $newTagInput)
                            .font(.caption)
                            .frame(width: 74)
                            .submitLabel(.done)
                            .onSubmit { commitNewTag() }
                        if !newTagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button("加") { commitNewTag() }
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(themeAccent)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                }
                .padding(.horizontal, 14)
            }
        }
    }

    private func commitNewTag() {
        let cleaned = Transaction.normalizeTags([newTagInput])
        if !cleaned.isEmpty {
            tags = Transaction.normalizeTags(tags + cleaned)
        }
        newTagInput = ""
    }

    private func receiptPreviewStrip(_ img: UIImage) -> some View {
        HStack(spacing: 10) {
            Button {
                showReceiptViewer = true
            } label: {
                HStack(spacing: 8) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    Text("已附小票图 · 点击查看大图")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.primary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                pendingReceiptData = nil
                removeExistingReceipt = true
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("移除小票图")
        }
        .padding(.horizontal, 14)
    }

    private var metadataBar: some View {
        VStack(spacing: 7) {
            HStack(spacing: 7) {
                Button {
                    isNoteFocused = false
                    showDatePicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption.weight(.medium))
                        Text(dateLabel)
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                    .foregroundStyle(Color.primary)
                }
                .buttonStyle(.plain)

                if !store.accounts.isEmpty {
                    let currentAcc = store.account(for: selectedAccountId)
                    Menu {
                        Button {
                            selectedAccountId = nil
                        } label: {
                            Label("不计入账户", systemImage: selectedAccountId == nil ? "checkmark" : "minus.circle")
                        }
                        Divider()
                        ForEach(store.accounts) { acc in
                            Button {
                                selectedAccountId = acc.id
                            } label: {
                                Label(acc.name, systemImage: selectedAccountId == acc.id ? "checkmark" : acc.icon)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: currentAcc?.icon ?? "creditcard")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(currentAcc?.color ?? Color.secondary)
                            Text(currentAcc?.name ?? "账户")
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            currentAcc != nil ? (currentAcc!.color.opacity(0.14)) : Color(.tertiarySystemFill),
                            in: Capsule()
                        )
                        .foregroundStyle(currentAcc != nil ? currentAcc!.color : Color.secondary)
                    }
                }

                Button {
                    lightHaptic()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showTagRow.toggle()
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "number")
                            .font(.caption2.weight(.semibold))
                        Text(tags.isEmpty ? "标签" : "\(tags.count)")
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        (!tags.isEmpty || showTagRow) ? (isImmersive ? currentTheme.buttonColor : themeAccent.opacity(0.14)) : Color(.tertiarySystemFill),
                        in: Capsule()
                    )
                    .foregroundStyle((!tags.isEmpty || showTagRow) ? (isImmersive ? currentTheme.onButtonColor : themeAccent) : Color.secondary)
                }
                .buttonStyle(.plain)

                PhotosPicker(selection: $receiptPickerItem, matching: .images) {
                    HStack(spacing: 3) {
                        Image(systemName: previewReceiptImage != nil ? "photo.fill" : "photo")
                            .font(.caption2.weight(.semibold))
                        Text("小票")
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        previewReceiptImage != nil ? (isImmersive ? currentTheme.buttonColor : themeAccent.opacity(0.14)) : Color(.tertiarySystemFill),
                        in: Capsule()
                    )
                    .foregroundStyle(previewReceiptImage != nil ? (isImmersive ? currentTheme.onButtonColor : themeAccent) : Color.secondary)
                }

                Spacer()
            }

            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                    TextField("添加备注（选填）", text: $note)
                        .font(.subheadline)
                        .focused($isNoteFocused)
                        .submitLabel(.done)
                    if !note.isEmpty {
                        Button {
                            note = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                if !ocrCandidateNotes.isEmpty {
                    Menu {
                        Section("选择识别内容填入备注") {
                            ForEach(ocrCandidateNotes, id: \.self) { candidate in
                                Button {
                                    lightHaptic()
                                    note = candidate
                                    isNoteFocused = false
                                } label: {
                                    Label(candidate, systemImage: note == candidate ? "checkmark" : "text.quote")
                                }
                            }
                        }
                        if !note.isEmpty {
                            Divider()
                            Button(role: .destructive) {
                                note = ""
                            } label: {
                                Label("清空备注", systemImage: "xmark.circle")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.caption2.weight(.semibold))
                            Text("候选")
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(currentTheme.buttonColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(currentTheme.onButtonColor)
                    }
                }
            }
        }
    }

    private var dateLabel: String {
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            return "今天"
        } else if cal.isDateInYesterday(date) {
            return "昨天"
        } else {
            return Formatters.shortDateFormatter.string(from: date)
        }
    }

    private var datePickerSheet: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "选择日期与时间",
                    selection: $date,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.graphical)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .padding()
                Spacer()
            }
            .navigationTitle("选择时间")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("回到今天") {
                        date = Date()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        showDatePicker = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private var keypadView: some View {
        let spacing: CGFloat = 8
        return VStack(spacing: spacing) {
            HStack(spacing: spacing) {
                digitKey("7")
                digitKey("8")
                digitKey("9")
                actionKey(systemName: "delete.left") { handleBackspace() }
            }
            HStack(spacing: spacing) {
                digitKey("4")
                digitKey("5")
                digitKey("6")
                operatorKey("+")
            }
            HStack(spacing: spacing) {
                digitKey("1")
                digitKey("2")
                digitKey("3")
                operatorKey("-")
            }
            HStack(spacing: spacing) {
                actionKey(title: "清零") {
                    expression = "0"
                }
                digitKey("0")
                digitKey(".")
                confirmKey
            }
        }
    }

    private func digitKey(_ value: String) -> some View {
        Button {
            isNoteFocused = false
            lightHaptic()
            appendDigitOrDot(value)
        } label: {
            Text(value)
                .font(.title2.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(Color.primary)
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
    }

    private func operatorKey(_ op: String) -> some View {
        Button {
            isNoteFocused = false
            lightHaptic()
            appendOperator(op)
        } label: {
            Text(op)
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(Color.primary)
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
    }

    private func actionKey(title: String? = nil, systemName: String? = nil, action: @escaping () -> Void) -> some View {
        Button {
            isNoteFocused = false
            lightHaptic()
            action()
        } label: {
            Group {
                if let systemName = systemName {
                    Image(systemName: systemName)
                        .font(.title3.weight(.medium))
                } else if let title = title {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .foregroundStyle(Color.primary)
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
    }

    private var confirmKey: some View {
        Button {
            isNoteFocused = false
            if hasPendingOperator {
                lightHaptic()
                if let result = evaluatedAmount {
                    expression = Formatters.plainAmount(max(0, result))
                }
            } else {
                saveAndDismiss()
            }
        } label: {
            Text(hasPendingOperator ? "=" : "保存")
                .font(.headline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    (hasPendingOperator || canSave) ? currentTheme.buttonColor : currentTheme.buttonColor.opacity(0.4),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(currentTheme.onButtonColor)
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.94))
        .disabled(!hasPendingOperator && !canSave)
    }

    // MARK: - Keypad Logic

    private func currentSegment() -> String {
        var result = ""
        for ch in expression.reversed() {
            if ch == "+" || ch == "-" {
                break
            }
            result.insert(ch, at: result.startIndex)
        }
        return result
    }

    private func appendDigitOrDot(_ token: String) {
        if expression.count >= 18 { return }

        if token == "." {
            let seg = currentSegment()
            if seg.contains(".") { return }
            if seg.isEmpty {
                expression.append("0.")
            } else {
                expression.append(".")
            }
            return
        }

        let seg = currentSegment()
        if let dotIndex = seg.firstIndex(of: ".") {
            let decimals = seg[seg.index(after: dotIndex)...]
            if decimals.count >= 2 { return }
        }

        if expression == "0" {
            expression = token
        } else if seg == "0" {
            expression.removeLast()
            expression.append(token)
        } else {
            expression.append(token)
        }
    }

    private func appendOperator(_ op: String) {
        guard let last = expression.last else { return }
        if last == "+" || last == "-" || last == "." {
            expression.removeLast()
            expression.append(op)
        } else {
            if let result = evaluatedAmount, hasPendingOperator {
                expression = Formatters.plainAmount(max(0, result)) + op
            } else {
                expression.append(op)
            }
        }
    }

    private func handleBackspace() {
        if expression.count <= 1 {
            expression = "0"
        } else {
            expression.removeLast()
        }
    }

    private func evaluateExpression(_ raw: String) -> Double? {
        var expr = raw.trimmingCharacters(in: .whitespaces)
        while expr.hasSuffix("+") || expr.hasSuffix("-") || expr.hasSuffix(".") {
            expr.removeLast()
        }
        guard !expr.isEmpty else { return 0 }

        var total: Double = 0
        var currentSign: Double = 1
        var buffer = ""

        for (idx, ch) in expr.enumerated() {
            if (ch == "+" || ch == "-") && idx > 0 {
                guard let val = Double(buffer) else { return nil }
                total += currentSign * val
                buffer = ""
                currentSign = (ch == "+") ? 1 : -1
            } else {
                buffer.append(ch)
            }
        }
        if !buffer.isEmpty {
            guard let val = Double(buffer) else { return nil }
            total += currentSign * val
        }
        return (total * 100).rounded() / 100
    }

    private func saveAndDismiss() {
        guard let finalAmount = evaluatedAmount, finalAmount > 0 else { return }
        commitNewTag()
        let rounded = (finalAmount * 100).rounded() / 100
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        // Persist compressed receipt if newly chosen
        var finalReceiptName: String? = removeExistingReceipt ? nil : existingReceiptName
        if let newImgData = pendingReceiptData,
           let savedName = ReceiptImageStore.saveCompressed(imageData: newImgData) {
            finalReceiptName = savedName
        }

        if var existing = liveEditingTransaction {
            existing.amount = rounded
            existing.type = type
            existing.categoryId = selectedCategoryId
            existing.accountId = selectedAccountId
            existing.note = trimmedNote
            existing.date = date
            existing.tags = Transaction.normalizeTags(tags)
            existing.receiptImageName = finalReceiptName
            if type == .income {
                existing.refundedAmount = 0
                existing.refundAccountId = nil
            } else if existing.refundedAmount > rounded {
                existing.refundedAmount = rounded
            }
            store.updateTransaction(existing)
        } else {
            let newTx = Transaction(
                amount: rounded,
                type: type,
                categoryId: selectedCategoryId,
                accountId: selectedAccountId,
                note: trimmedNote,
                date: date,
                tags: tags,
                receiptImageName: finalReceiptName
            )
            store.addTransaction(newTx)
        }

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        dismiss()
    }

    private func lightHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
}

// MARK: - Refund / Reimbursement Sheet

struct RefundTransactionSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let transaction: Transaction

    @State private var refundText: String = ""
    @State private var refundAccountId: String = ""

    private var parsedRefund: Double {
        let raw = Double(refundText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        return min(transaction.amount, max(0, (raw * 100).rounded() / 100))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("原支出金额")
                            .foregroundStyle(Color.secondary)
                        Spacer()
                        Text(Formatters.currency(transaction.amount))
                            .font(.headline)
                            .monospacedDigit()
                    }

                    HStack {
                        Text("退款/报销额")
                        Spacer()
                        Text("¥")
                            .foregroundStyle(Color.secondary)
                        TextField("输入金额", text: $refundText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 120)
                    }

                    HStack(spacing: 10) {
                        Button("全额退款") {
                            refundText = Formatters.plainAmount(transaction.amount)
                        }
                        .buttonStyle(.bordered)
                        .font(.caption.weight(.medium))

                        Button("一半（AA）") {
                            refundText = Formatters.plainAmount((transaction.amount / 2.0 * 100).rounded() / 100)
                        }
                        .buttonStyle(.bordered)
                        .font(.caption.weight(.medium))

                        if transaction.hasRefund {
                            Button("清除退款", role: .destructive) {
                                refundText = "0"
                            }
                            .buttonStyle(.bordered)
                            .font(.caption.weight(.medium))
                        }
                    }
                    .padding(.vertical, 2)
                } footer: {
                    Text("冲抵后净支出为 \(Formatters.currency(max(0, transaction.amount - parsedRefund)))，所有统计与预算均按净支出计算，不虚增收入。")
                }

                if !store.accounts.isEmpty {
                    Section("退回资金账户") {
                        Picker("退回账户", selection: $refundAccountId) {
                            Text("不计入账户").tag("")
                            ForEach(store.accounts) { acc in
                                Text(acc.name).tag(acc.id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("退款 / 报销冲抵")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认") {
                        store.recordRefund(
                            for: transaction.id,
                            refundedAmount: parsedRefund,
                            refundAccountId: refundAccountId.isEmpty ? nil : refundAccountId
                        )
                        let gen = UINotificationFeedbackGenerator()
                        gen.notificationOccurred(.success)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                if transaction.hasRefund {
                    refundText = Formatters.plainAmount(transaction.effectiveRefunded)
                    refundAccountId = transaction.refundAccountId ?? transaction.accountId ?? ""
                } else {
                    refundText = Formatters.plainAmount(transaction.amount)
                    refundAccountId = transaction.accountId ?? ""
                }
            }
        }
    }
}

// MARK: - Full-Screen Receipt Image Viewer

struct ReceiptImageViewerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage

    @State private var scale: CGFloat = 1.0

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(scale)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { val in
                                    scale = min(max(val, 1.0), 4.0)
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                scale = (scale > 1.0) ? 1.0 : 2.2
                            }
                        }
                }
            }
            .navigationTitle("账单小票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(Color.white)
                }
            }
        }
    }
}
