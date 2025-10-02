//
//  ManageCurrenciesView.swift
//  Expenses
//
//  Created by Abi Fathullah Abdullah on 02/10/2025.
//

import SwiftUI
import SwiftData

struct ManageCurrenciesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \CurrencyRate.code) private var rates: [CurrencyRate]

    let baseCurrencyCode: String

    @State private var newCode: String = ""
    @State private var newRateString: String = ""

    // Edit currency support
    @State private var editingRate: CurrencyRate?
    @State private var editCode: String = ""
    @State private var editRateString: String = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Currencies & Rates (base: \(baseCurrencyCode))")) {
                    ForEach(rates) { rate in
                        CurrencyRateRow(rate: rate, baseCurrencyCode: baseCurrencyCode)
                            .swipeActions {
                                if rate.code != baseCurrencyCode {
                                    Button {
                                        startEdit(rate)
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    .tint(.blue)

                                    Button(role: .destructive) {
                                        deleteRate(rate)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                    }
                }

                Section(header: Text("Add Currency")) {
                    HStack {
                        TextField("Code (e.g., USD)", text: $newCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .onChange(of: newCode) { _, newValue in
                                newCode = newValue.uppercased()
                            }
                        TextField("Rate", text: $newRateString)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Button("Add") {
                            addNewCurrency()
                        }
                        .disabled(!canAdd)
                    }
                    Text("Rates show how much foreign currency 1 \(baseCurrencyCode) equals. Example: if 1 \(baseCurrencyCode) = 0.31 SGD, set SGD rate to 0.31.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Manage Currencies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        try? context.save()
                        dismiss()
                    }
                }
            }
            .sheet(item: $editingRate) { rate in
                NavigationView {
                    Form {
                        Section(header: Text("Edit \(rate.code)")) {
                            TextField("Currency Code (3 letters)", text: $editCode)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .onChange(of: editCode) { _, newValue in
                                    editCode = newValue.uppercased()
                                }
                            TextField("Exchange Rate", text: $editRateString)
                                .keyboardType(.decimalPad)
                            if let validation = editValidationMessage(for: rate, proposedCode: editCode, proposedRate: editRateString) {
                                Text(validation)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                            }
                        }
                        
                        Section {
                            Text("Exchange rates show how much foreign currency 1 \(baseCurrencyCode) equals. Example: if 1 \(baseCurrencyCode) = 0.31 SGD, set SGD rate to 0.31.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .navigationTitle("Edit Currency")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") {
                                editingRate = nil
                            }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                saveEditedCurrency(rate)
                                editingRate = nil
                            }
                            .disabled(!isValidEdit(for: rate, proposedCode: editCode, proposedRate: editRateString))
                        }
                    }
                }
            }
        }
    }

    private func startEdit(_ rate: CurrencyRate) {
        guard rate.code != baseCurrencyCode else { return }
        editingRate = rate
        editCode = rate.code
        editRateString = String(rate.rate)
    }

    private func deleteRate(_ rate: CurrencyRate) {
        guard rate.code != baseCurrencyCode else { return }
        context.delete(rate)
        try? context.save()
    }

    private var canAdd: Bool {
        let code = newCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let rate = Double(newRateString.replacingOccurrences(of: ",", with: "."))
        guard code.count == 3, rate != nil else { return false }
        guard !rates.contains(where: { $0.code == code }) else { return false }
        return true
    }

    private func addNewCurrency() {
        let code = newCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let rate = Double(newRateString.replacingOccurrences(of: ",", with: ".")) else { return }
        let newRate = CurrencyRate(code: code, rate: rate, isBase: false)
        context.insert(newRate)
        try? context.save()
        newCode = ""
        newRateString = ""
    }

    // Edit helpers
    private func isValidEdit(for rate: CurrencyRate, proposedCode: String, proposedRate: String) -> Bool {
        let code = proposedCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let rateValue = Double(proposedRate.replacingOccurrences(of: ",", with: "."))
        
        guard code.count == 3 else { return false }
        guard code != baseCurrencyCode else { return false }
        guard !rates.contains(where: { $0.code == code && $0.id != rate.id }) else { return false }
        guard rateValue != nil && rateValue! > 0 else { return false }
        
        return true
    }

    private func editValidationMessage(for rate: CurrencyRate, proposedCode: String, proposedRate: String) -> String? {
        let code = proposedCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let rateValue = Double(proposedRate.replacingOccurrences(of: ",", with: "."))
        
        if code.isEmpty && proposedRate.isEmpty { return nil }
        
        if !code.isEmpty && code.count != 3 { return "Code must be exactly 3 letters." }
        if code == baseCurrencyCode { return "Cannot use base currency code." }
        if rates.contains(where: { $0.code == code && $0.id != rate.id }) { return "That code already exists." }
        
        if !proposedRate.isEmpty && (rateValue == nil || rateValue! <= 0) { return "Rate must be a positive number." }
        
        return nil
    }

    private func saveEditedCurrency(_ rate: CurrencyRate) {
        let newCode = editCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let newRate = Double(editRateString.replacingOccurrences(of: ",", with: ".")) else { return }
        guard isValidEdit(for: rate, proposedCode: newCode, proposedRate: editRateString) else { return }
        
        let oldCode = rate.code
        rate.code = newCode
        rate.rate = newRate
        
        do {
            try context.save()
            if oldCode != newCode {
                try updateExpensesCurrency(from: oldCode, to: newCode)
            }
            try context.save()
        } catch {
            print("Edit failed: \(error)")
        }
    }

    private func updateExpensesCurrency(from oldCode: String, to newCode: String) throws {
        var descriptor = FetchDescriptor<Expense>()
        descriptor.predicate = #Predicate { $0.currency == oldCode }
        let items = try context.fetch(descriptor)
        for exp in items {
            exp.currency = newCode
        }
    }
}

private struct CurrencyRateRow: View {
    @Bindable var rate: CurrencyRate
    let baseCurrencyCode: String

    var body: some View {
        HStack {
            Text(rate.code)
                .font(rate.code == baseCurrencyCode ? .headline : .body)
            Spacer()
            TextField("Rate", value: $rate.rate, format: .number)
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                .disabled(rate.code == baseCurrencyCode)
        }
    }
}
