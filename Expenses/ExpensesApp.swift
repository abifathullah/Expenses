//
//  ExpensesApp.swift
//  Expenses
//
//  Created by Abi Fathullah Abdullah on 02/10/2025.
//

import SwiftUI
import SwiftData

@main
struct ExpensesApp: App {
    var sharedModelContainer: ModelContainer = Self.makeContainer()

    private static func makeContainer() -> ModelContainer {
        let schema = Schema([
            Expense.self,
            CurrencyRate.self,
            RecurringExpense.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not open the expense store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
