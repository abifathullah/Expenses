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
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // Development-only recovery: remove the local store and retry.
            // This will wipe existing data. Do not ship this behavior to production.
            print("ModelContainer creation failed: \(error). Attempting destructive reset of local store.")
            do {
                let fm = FileManager.default
                let appSupport = try fm.url(for: .applicationSupportDirectory,
                                            in: .userDomainMask,
                                            appropriateFor: nil,
                                            create: true)
                // SwiftData keeps its SQLite store under Application Support by default.
                // Removing this directory is a blunt but effective dev-time reset.
                if fm.fileExists(atPath: appSupport.path) {
                    try fm.removeItem(at: appSupport)
                }
            } catch {
                print("Failed to remove Application Support directory: \(error)")
            }

            do {
                return try ModelContainer(for: schema, configurations: [configuration])
            } catch {
                fatalError("Could not create ModelContainer after reset: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
