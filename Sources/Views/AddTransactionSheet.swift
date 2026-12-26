import SwiftUI
import UIKit

struct AddTransactionSheet: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss

    let editingTransaction: Transaction?

    @State private var type: TransactionType = .expense
    @State private var selectedCategoryId: String = "exp_food"
    @State private var expression: String = "0"
    @State private var note: String = ""
    @State private var date: Date = Date()
    @State private var showDatePicker: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @FocusState private var isNoteFocused: Bool

    init(editingTransaction: Transaction? = nil) {
        self.editingTransaction = editingTransaction
    }

    private var availableCategories: [Category] {
        store.categories(for: type)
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
                                .foregroundStyle(.red)
                        }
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
                    expression = Formatters.plainAmount(tx.amount)
                    note = tx.note
                    date = tx.date
                } else {
                    selectedCategoryId = store.categories(for: .expense).first?.id ?? "exp_food"
                }
            }
            .onChange(of: type) { _, newType in
                let list = store.categories(for: newType)
                if !list.contains(where: { $0.id == selectedCategoryId }) {
                    selectedCategoryId = list.first?.id ?? (newType == .expense ? "exp_other" : "inc_other")
                }
            }
        }
    }

    // MARK: - Subviews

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
                    .foregroundStyle(.secondary)
                if hasPendingOperator, let result = evaluatedAmount {
                    Text("= ¥\(Formatters.plainAmount(result))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("¥")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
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
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private var metadataBar: some View {
        HStack(spacing: 10) {
            Button {
                isNoteFocused = false
                showDatePicker = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.caption.weight(.medium))
                    Text(dateLabel)
                        .font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Color(.tertiarySystemFill), in: Capsule())
                .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                Image(systemName: "pencil")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("添加备注（选填）", text: $note)
                    .font(.subheadline)
                    .focused($isNoteFocused)
                    .submitLabel(.done)
            }
            .padding(.horizontal, 12)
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
                .foregroundStyle(.primary)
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
                .foregroundStyle(.primary)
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
            .foregroundStyle(.primary)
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
                    (hasPendingOperator || canSave) ? Color.accentColor : Color.accentColor.opacity(0.4),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(.white)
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
        if last == "+" || last == "-" {
            expression.removeLast()
            expression.append(op)
        } else if last == "." {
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
            existing.note = trimmedNote
            existing.date = date
            store.updateTransaction(existing)
        } else {
            let newTx = Transaction(
                amount: rounded,
                type: type,
                categoryId: selectedCategoryId,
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
