import SwiftUI
import SwiftData

struct ManageRecurringExpensesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \RecurringExpense.title) private var rules: [RecurringExpense]
    @State private var editing: RecurringExpense?
    @State private var adding = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            List {
                ForEach(rules) { rule in
                    Button {
                        editing = rule
                    } label: {
                        VStack(alignment: .leading) {
                            Text(rule.title)
                            Text("\(rule.amount, format: .number) \(rule.currency) · day \(Calendar.current.component(.day, from: rule.startDate)) · \(rule.isActive ? "Active" : "Paused")")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete(perform: delete)
            }
            .navigationTitle("Recurring Expenses")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Add") { adding = true } }
            }
            .sheet(isPresented: $adding) { RecurringExpenseEditor(rule: nil) }
            .sheet(item: $editing) { rule in RecurringExpenseEditor(rule: rule) }
            .alert("Unable to save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(rules[index]) }
        do { try context.save() } catch { errorMessage = error.localizedDescription }
    }
}

private struct RecurringExpenseEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let rule: RecurringExpense?

    @State private var title: String
    @State private var currency: String
    @State private var amount: String
    @State private var exchangeRate: String
    @State private var category: String
    @State private var startDate: Date
    @State private var isActive: Bool
    @State private var errorMessage: String?

    init(rule: RecurringExpense?) {
        self.rule = rule
        _title = State(initialValue: rule?.title ?? "")
        _currency = State(initialValue: rule?.currency ?? "")
        _amount = State(initialValue: rule.map { String($0.amount) } ?? "")
        _exchangeRate = State(initialValue: rule.map { String($0.exchangeRate) } ?? "1")
        _category = State(initialValue: rule?.category ?? "Other")
        _startDate = State(initialValue: rule?.startDate ?? .now)
        _isActive = State(initialValue: rule?.isActive ?? true)
    }

    private func number(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }

    private var valid: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !currency.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let amount = number(amount), amount.isFinite, amount > 0,
              let rate = number(exchangeRate), rate.isFinite, rate > 0 else { return false }
        return true
    }

    var body: some View {
        NavigationView {
            Form {
                TextField("Title", text: $title)
                TextField("Currency code", text: $currency)
                    .textInputAutocapitalization(.characters)
                TextField("Amount", text: $amount).keyboardType(.decimalPad)
                TextField("Exchange rate", text: $exchangeRate).keyboardType(.decimalPad)
                TextField("Category", text: $category)
                DatePicker("Start date", selection: $startDate, displayedComponents: .date)
                    .disabled(rule != nil)
                Toggle("Active", isOn: $isActive)
                Text("Expenses are generated on launch, including missed months. Shorter months use their last day. Paused months are generated when resumed. The start date cannot be changed after creation.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle(rule == nil ? "Add Recurring Expense" : "Edit Recurring Expense")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!valid) }
            }
            .alert("Unable to save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }

    private func save() {
        guard valid, let amountValue = number(amount), let rateValue = number(exchangeRate) else { return }
        let item = rule ?? RecurringExpense(title: title, currency: currency, amount: amountValue,
                                            exchangeRate: rateValue, startDate: startDate)
        item.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        item.currency = currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        item.amount = amountValue
        item.exchangeRate = rateValue
        let trimmedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        item.category = trimmedCategory.isEmpty ? "Other" : trimmedCategory
        item.isActive = isActive
        if rule == nil { context.insert(item) }
        do {
            try context.save()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
