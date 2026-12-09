import SwiftUI
import Charts

/// Analytics for the calendar month containing `selectedMonth`.
struct CategoryAnalyticsView: View {
    let expenses: [Expense]
    let selectedMonth: Date

    @AppStorage("monthlyBudgetMYR") private var monthlyBudget = 0.0
    @State private var showingBudgetEditor = false
    @Environment(\.calendar) private var calendar

    private struct CategoryTotal: Identifiable {
        let name: String
        let amount: Double
        var id: String { name }
    }

    private var analytics: (categories: [CategoryTotal], total: Double, excluded: Int) {
        var totals: [String: Double] = [:]
        var total = 0.0
        var excluded = 0

        for expense in expenses where calendar.isDate(expense.date, equalTo: selectedMonth, toGranularity: .month) {
            let rate = expense.exchangeRate
            guard rate.isFinite, rate > 0, expense.amount.isFinite else {
                excluded += 1
                continue
            }
            let amount = expense.amount / rate
            let trimmed = expense.category.trimmingCharacters(in: .whitespacesAndNewlines)
            let category = trimmed.isEmpty ? "Other" : trimmed
            let categoryTotal = (totals[category] ?? 0) + amount
            let newTotal = total + amount
            guard amount.isFinite, categoryTotal.isFinite, newTotal.isFinite else {
                excluded += 1
                continue
            }
            totals[category] = categoryTotal
            total = newTotal
        }

        return (totals.map { CategoryTotal(name: $0.key, amount: $0.value) }
            .sorted { $0.amount == $1.amount ? $0.name < $1.name : $0.amount > $1.amount }, total, excluded)
    }

    var body: some View {
        let result = analytics
        let budget = monthlyBudget.isFinite && monthlyBudget > 0 ? monthlyBudget : 0

        List {
            Section {
                LabeledContent("Spent", value: result.total.formatted(.currency(code: "MYR")))
                if budget > 0 {
                    LabeledContent("Monthly budget", value: budget.formatted(.currency(code: "MYR")))
                    LabeledContent(result.total > budget ? "Over budget" : "Remaining",
                                   value: abs(budget - result.total).formatted(.currency(code: "MYR")))
                    ProgressView(value: min(max(result.total / budget, 0), 1))
                        .tint(result.total > budget ? .red : .accentColor)
                    if (result.total / budget).isFinite {
                        Text("\(result.total / budget, format: .percent.precision(.fractionLength(0))) of budget used")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Set a monthly budget to track your spending against it.")
                        .foregroundStyle(.secondary)
                }
                Button(budget > 0 ? "Edit budget" : "Set budget") {
                    showingBudgetEditor = true
                }
            } header: {
                Text(selectedMonth, format: .dateTime.month(.wide).year())
            } footer: {
                Text("One MYR budget applies to every month.")
            }

            Section("Spending by category") {
                if result.categories.isEmpty {
                    Text("No valid expenses for this month.")
                        .foregroundStyle(.secondary)
                } else {
                    Chart(result.categories) { category in
                        BarMark(
                            x: .value("Amount (MYR)", category.amount),
                            y: .value("Category", category.name)
                        )
                    }
                    .frame(height: CGFloat(max(result.categories.count, 1)) * 44 + 40)
                    .accessibilityLabel("Spending by category in Malaysian ringgit")

                    ForEach(result.categories) { category in
                        LabeledContent(category.name, value: category.amount.formatted(.currency(code: "MYR")))
                    }
                }
            }

            if result.excluded > 0 {
                Section {
                    Text("\(result.excluded) expense(s) excluded because their amount or exchange rate could not be converted safely.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Analytics")
        .sheet(isPresented: $showingBudgetEditor) {
            MonthlyBudgetEditor(budget: $monthlyBudget)
        }
    }
}

private struct MonthlyBudgetEditor: View {
    @Binding var budget: Double
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var input = ""
    @State private var showError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Amount in MYR", text: $input)
                        .keyboardType(.decimalPad)
                    if showError {
                        Text("Enter a valid amount greater than zero.")
                            .foregroundStyle(.red)
                    }
                } footer: {
                    Text("This budget applies to every month. Remove it to stop tracking a budget.")
                }
                if budget.isFinite && budget > 0 {
                    Button("Remove budget", role: .destructive) {
                        budget = 0
                        dismiss()
                    }
                }
            }
            .navigationTitle("Monthly Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
            .onAppear {
                if budget.isFinite && budget > 0 {
                    input = budget.formatted(.number.locale(locale).grouping(.never))
                }
            }
        }
    }

    private func save() {
        guard let value = try? Decimal.FormatStyle(locale: locale).parseStrategy.parse(input),
              value > 0 else {
            showError = true
            return
        }
        let amount = NSDecimalNumber(decimal: value).doubleValue
        guard amount.isFinite, amount > 0 else {
            showError = true
            return
        }
        budget = amount
        dismiss()
    }
}
