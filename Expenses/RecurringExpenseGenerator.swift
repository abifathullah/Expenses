import Foundation
import SwiftData

/// Call on the main actor with a dedicated context at launch. Saves generated expenses
/// and their progress together; a failed save must be handled by the caller.
enum RecurringExpenseGenerator {
    @MainActor
    static func generateDue(in context: ModelContext, through now: Date = .now,
                            calendar: Calendar = .current) throws {
        let rules = try context.fetch(FetchDescriptor<RecurringExpense>())
        let today = calendar.startOfDay(for: now)
        guard let currentMonth = calendar.dateInterval(of: .month, for: today)?.start else { return }

        for rule in rules where rule.isActive {
            guard let startMonth = calendar.dateInterval(of: .month, for: rule.startDate)?.start else { continue }
            var month = startMonth
            if let last = rule.lastGeneratedMonth,
               let lastMonth = calendar.dateInterval(of: .month, for: last)?.start,
               let next = calendar.date(byAdding: .month, value: 1, to: lastMonth) {
                month = max(startMonth, next)
            }
            let day = calendar.component(.day, from: rule.startDate)
            while month <= currentMonth {
                guard let days = calendar.range(of: .day, in: .month, for: month),
                      let occurrence = calendar.date(byAdding: .day, value: min(day, days.count) - 1, to: month) else { break }
                if occurrence > today { break }
                let expense = Expense(title: rule.title, currency: rule.currency, amount: rule.amount,
                                      exchangeRate: rule.exchangeRate, date: occurrence, timestamp: now)
                expense.category = rule.category
                context.insert(expense)
                rule.lastGeneratedMonth = month
                guard let next = calendar.date(byAdding: .month, value: 1, to: month), next > month else { break }
                month = next
            }
        }
        if context.hasChanges {
            try context.save()
        }
    }
}
