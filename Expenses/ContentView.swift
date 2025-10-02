//
//  ContentView.swift
//  Expenses
//
//  Created by Abi Fathullah Abdullah on 02/10/2025.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var context

    @Query(sort: [SortDescriptor<Expense>(\.date, order: .reverse)]) private var expenses: [Expense]
    @Query(sort: [SortDescriptor<CurrencyRate>(\.code, order: .forward)]) private var currencyRates: [CurrencyRate]

    @State private var title: String = ""
    @State private var currency: String = "MYR"
    @State private var amount: String = ""
    @State private var date: Date = Date()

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
        NavigationView {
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
                Text("Total for \(monthName(for: selectedMonth)) \(String(selectedYear)): RM \(selectedMonthlyTotal(), specifier: "%.2f")")
                    .font(.headline)
                    .padding(.bottom, 5)

                // Expenses list
                List {
                    ForEach(filteredExpenses) { expense in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(expense.title)
                                    .font(.headline)
                                Text("\(expense.date, formatter: dateFormatter)")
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
            .task {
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
        guard !title.isEmpty, let amt = Double(amount) else { return }
        let rate = currentRate(for: currency)
        let newExpense = Expense(
            title: title,
            currency: currency,
            amount: amt,
            exchangeRate: rate,
            date: date,
            timestamp: Date(),
        )
        context.insert(newExpense)
        do {
            try context.save()
        } catch {
            print("Save failed: \(error)")
        }
        title = ""
        currency = "MYR"
        amount = ""
        date = Date()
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
            .map { $0.amount * (1 / $0.exchangeRate) }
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
