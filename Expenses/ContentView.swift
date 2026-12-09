//
//  ContentView.swift
//  Expenses
//
//  Created by Abi Fathullah Abdullah on 02/10/2025.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(\.modelContext) private var context

    @Query(sort: [SortDescriptor<Expense>(\.date, order: .reverse)]) private var expenses: [Expense]
    @Query(sort: [SortDescriptor<CurrencyRate>(\.code, order: .forward)]) private var currencyRates: [CurrencyRate]

    @State private var title: String = ""
    @State private var currency: String = "MYR"
    @State private var amount: String = ""
    @State private var date: Date = Date()
    @State private var category = "Other"
    @State private var showRecurring = false
    @State private var showExporter = false
    @State private var csvDocument: ExpenseCSVDocument?
    @State private var errorMessage: String?
    private let categories = ["Food", "Transport", "Shopping", "Bills", "Travel", "Health", "Other"]

    private var selectedMonthDate: Date {
        Calendar.current.date(from: DateComponents(year: selectedYear, month: selectedMonth, day: 1)) ?? Date()
    }

    // Filters
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())

    // Manage currencies sheet
    @State private var showManageCurrencies: Bool = false

    // Available years from 2015 up to the latest of (current year, data's max year), descending
    private var availableYears: [Int] {
        let cal = Calendar.current
        let yearsInData = expenses.map { cal.component(.year, from: $0.date) }
        let currentYear = cal.component(.year, from: Date())
        let maxYear = max(currentYear, yearsInData.max() ?? currentYear)
        guard maxYear >= 2015 else { return [currentYear] }
        return Array(stride(from: maxYear, through: 2015, by: -1))
    }

    // Dynamic list of supported currencies from stored rates
    private var supportedCurrencies: [String] {
        currencyRates.map { $0.code }.sorted()
    }

    // Filtered expenses based on selected year and month
    private var filteredExpenses: [Expense] {
        let cal = Calendar.current
        return expenses.filter {
            cal.component(.year, from: $0.date) == selectedYear &&
            cal.component(.month, from: $0.date) == selectedMonth
        }
    }

    var body: some View {
        NavigationStack {
            VStack {
                HStack {
                    TextField("Expenses", text: $title)
                        .textFieldStyle(.roundedBorder)
                }
                .padding(.horizontal) // removed top padding

                HStack {
                    Picker("Currency", selection: $currency) {
                        ForEach(supportedCurrencies, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()

                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)

                    DatePicker("Date", selection: $date, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .labelsHidden()

                    Button(action: addExpense) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                }
                .padding()

                HStack {
                    Label("Category", systemImage: "square.grid.2x2")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("Category", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                }
                .padding(.horizontal)
                Divider()

                // Filters (Year & Month)
                HStack {
                    Picker("Year", selection: $selectedYear) {
                        ForEach(availableYears, id: \.self) { year in
                            Text(String(year)).tag(year) // ensure no thousands separators
                        }
                    }
                    .pickerStyle(.menu)

                    Picker("Month", selection: $selectedMonth) {
                        ForEach(1...12, id: \.self) { month in
                            Text(monthName(for: month)).tag(month)
                        }
                    }
                    .pickerStyle(.menu)
                }
                .padding(.horizontal)

                // Selected month/year total
                VStack(alignment: .leading, spacing: 6) {
                    Text("MONTHLY SPENDING · MYR")
                        .font(.caption.bold()).tracking(1.2)
                    Text(selectedMonthlyTotal(), format: .currency(code: "MYR"))
                        .font(.largeTitle.bold())
                    Text("Converted using the rate saved with each expense")
                        .font(.caption)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal)

                // Expenses list
                List {
                    ForEach(filteredExpenses) { expense in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(expense.title)
                                    .font(.headline)
                                Text("\(expense.category) · \(expense.date, formatter: dateFormatter)")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text("\(expense.currency) \(expense.amount, specifier: "%.2f")")
                                    .bold()
                                // Optional: show rate used
                                Text("Rate: \(expense.exchangeRate, specifier: "%.4f")")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .onDelete(perform: deleteFilteredExpense)
                }
            }
            .navigationTitle("Monthly Expenses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        NavigationLink {
                            CategoryAnalyticsView(expenses: expenses, selectedMonth: selectedMonthDate)
                        } label: {
                            Label("Analytics & Budget", systemImage: "chart.bar.xaxis")
                        }
                        Button {
                            showRecurring = true
                        } label: {
                            Label("Recurring Expenses", systemImage: "repeat")
                        }
                        Button {
                            exportExpenses()
                        } label: {
                            Label("Export This Month as CSV", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            showManageCurrencies = true
                        } label: {
                            Label("Manage Currencies & Rates", systemImage: "list.bullet.rectangle.portrait")
                        }
                    } label: {
                        Label("Currencies", systemImage: "coloncurrencysign.circle")
                    }
                }
            }
            .sheet(isPresented: $showManageCurrencies) {
                ManageCurrenciesView(baseCurrencyCode: "MYR")
            }
            .sheet(isPresented: $showRecurring) {
                ManageRecurringExpensesView()
            }
            .fileExporter(isPresented: $showExporter, document: csvDocument, contentType: .commaSeparatedText, defaultFilename: "expenses") { result in
                if case .failure(let error) = result { errorMessage = error.localizedDescription }
            }
            .alert("Unable to complete action", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
            .tint(.teal)
            .task {
                do {
                    try RecurringExpenseGenerator.generateDue(in: ModelContext(context.container))
                } catch {
                    errorMessage = "Could not generate recurring expenses: \(error.localizedDescription)"
                }
                await ensureDefaultRates()
                // Ensure the current picker selection is valid
                if !supportedCurrencies.contains(currency) {
                    currency = "MYR"
                }
            }
        }
    }

    // MARK: - Add expense
    private func addExpense() {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let amt = Double(amount.replacingOccurrences(of: ",", with: ".")), amt.isFinite, amt > 0 else {
            errorMessage = "Enter a title and a positive amount."
            return
        }
        let rate = currentRate(for: currency)
        let newExpense = Expense(
            title: title,
            currency: currency,
            amount: amt,
            exchangeRate: rate,
            date: date,
            timestamp: Date(),
        )
        newExpense.category = category
        context.insert(newExpense)
        do {
            try context.save()
        } catch {
            print("Save failed: \(error)")
        }
        title = ""
        category = "Other"
        currency = "MYR"
        amount = ""
        date = Date()
    }

    private func exportExpenses() {
        do {
            csvDocument = try ExpenseCSVDocument(expenses: filteredExpenses)
            showExporter = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Delete (from filtered list)
    private func deleteFilteredExpense(at offsets: IndexSet) {
        let itemsToDelete = offsets.map { filteredExpenses[$0] }
        for item in itemsToDelete {
            context.delete(item)
        }
        try? context.save()
    }

    // MARK: - Selected month/year total (in base currency MYR)
    private func selectedMonthlyTotal() -> Double {
        // Convert each expense to base currency using stored exchangeRate
        filteredExpenses
            .filter { $0.exchangeRate.isFinite && $0.exchangeRate > 0 && $0.amount.isFinite && ($0.amount / $0.exchangeRate).isFinite }
            .map { $0.amount / $0.exchangeRate }
            .reduce(0, +)
    }

    private func monthName(for month: Int) -> String {
        let df = DateFormatter()
        return df.monthSymbols[month - 1]
    }

    private func currentRate(for code: String) -> Double {
        currencyRates.first(where: { $0.code == code })?.rate ?? 1.0
    }

    // Seed default currencies if none exist
    private func ensureDefaultRates() async {
        // Basic defaults; user can edit later
        let defaults: [(String, Double, Bool)] = [
            ("MYR", 1.0, true),
            ("SGD", 0.31, false),
            ("THB", 7.70, false)
        ]
        var mutated = false
        for (code, rate, isBase) in defaults {
            if currencyRates.first(where: { $0.code == code }) == nil {
                let newRate = CurrencyRate(code: code, rate: rate, isBase: isBase)
                context.insert(newRate)
                mutated = true
            }
        }
        if mutated {
            try? context.save()
        }
    }
}

private let dateFormatter: DateFormatter = {
    let df = DateFormatter()
    df.dateStyle = .medium
    return df
}()


#Preview {
    ContentView()
        .modelContainer(for: [Expense.self, CurrencyRate.self], inMemory: false)
}
