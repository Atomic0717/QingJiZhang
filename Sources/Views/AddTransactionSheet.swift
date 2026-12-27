import SwiftUI
import PhotosUI
import UIKit

struct AddTransactionSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue

    let editingTransaction: Transaction?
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
    @State private var showDatePicker: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var ocrBannerText: String?
    @State private var ocrRawText: String = ""
    @State private var showRawOCRText: Bool = false
    @State private var pickedPhotoItem: PhotosPickerItem?
    @State private var isScanningImage: Bool = false
    @FocusState private var isNoteFocused: Bool

    init(
        editingTransaction: Transaction? = nil,
        initialDate: Date? = nil,
        draft: TransactionDraft? = nil,
        initialType: TransactionType? = nil,
        initialCategoryId: String? = nil,
        initialAccountId: String? = nil
    ) {
        self.editingTransaction = editingTransaction
        self.initialDate = initialDate
        self.initialDraft = draft
        self.initialType = initialType
        self.initialCategoryId = initialCategoryId
        self.initialAccountId = initialAccountId
    }

    private var themeAccent: Color {
        (ThemeColorOption(rawValue: themeColorRaw) ?? .blue).color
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
                // OCR review banner when populated from screenshot
                if let banner = ocrBannerText {
                    ocrReviewBanner(banner)
                }

                // Amount display header
                amountHeader
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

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
                    .padding(.vertical, 14)
                }
                .onTapGesture {
                    isNoteFocused = false
                }

                Divider()

                // Frequent note chips (1-tap fill)
                if !frequentNotes.isEmpty {
                    frequentNotesBar
                        .padding(.top, 8)
                        .background(Color(.secondarySystemGroupedBackground))
                }

                // Compact date & note bar
                metadataBar
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(.secondarySystemGroupedBackground))

                // Custom numeric keypad
                keypadView
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(Color(.systemGroupedBackground))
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
            .alert("删除这条记录？", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    if let tx = editingTransaction {
                        store.deleteTransaction(id: tx.id)
                    }
                    dismiss()
                }
            } message: {
                Text("删除后将无法撤销。")
            }
            .onAppear {
                if let tx = editingTransaction {
                    type = tx.type
                    selectedCategoryId = tx.categoryId
                    selectedAccountId = tx.accountId
                    expression = Formatters.plainAmount(tx.amount)
                    note = tx.note
                    date = tx.date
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
        type = draft.type
        selectedCategoryId = draft.categoryId
        selectedAccountId = draft.accountId
        if let amt = draft.amount, amt > 0 {
            expression = Formatters.plainAmount(amt)
        }
        if !draft.note.isEmpty {
            note = draft.note
        }
        ocrBannerText = draft.sourceLabel
        ocrRawText = draft.rawOCRText
        showRawOCRText = false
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
            selectedCategoryId = category.id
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
                Text(category.name)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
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
                                isActive ? themeAccent.opacity(0.16) : Color(.tertiarySystemFill),
                                in: Capsule()
                            )
                            .foregroundStyle(isActive ? themeAccent : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private var metadataBar: some View {
        HStack(spacing: 8) {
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
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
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
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        currentAcc != nil ? (currentAcc!.color.opacity(0.14)) : Color(.tertiarySystemFill),
                        in: Capsule()
                    )
                    .foregroundStyle(currentAcc != nil ? currentAcc!.color : Color.secondary)
                }
            }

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
                .frame(height: 50)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(Color.primary)
        }
        .buttonStyle(.plain)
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
                .frame(height: 50)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(Color.primary)
        }
        .buttonStyle(.plain)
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
            .frame(height: 50)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .foregroundStyle(Color.primary)
        }
        .buttonStyle(.plain)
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
                .frame(height: 50)
                .background(
                    (hasPendingOperator || canSave) ? themeAccent : themeAccent.opacity(0.4),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(Color.white)
        }
        .buttonStyle(.plain)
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
        let rounded = (finalAmount * 100).rounded() / 100
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        if var existing = editingTransaction {
            existing.amount = rounded
            existing.type = type
            existing.categoryId = selectedCategoryId
            existing.accountId = selectedAccountId
            existing.note = trimmedNote
            existing.date = date
            store.updateTransaction(existing)
        } else {
            let newTx = Transaction(
                amount: rounded,
                type: type,
                categoryId: selectedCategoryId,
                accountId: selectedAccountId,
                note: trimmedNote,
                date: date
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
