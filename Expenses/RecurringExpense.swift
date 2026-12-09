import Foundation
import SwiftData

@Model
final class RecurringExpense {
    var id: UUID
    var title: String
    var currency: String
    var amount: Double
    var exchangeRate: Double
    var category: String
    var startDate: Date
    var isActive: Bool
    // The first day of the last processed month, not the clamped occurrence date.
    var lastGeneratedMonth: Date?

    init(title: String, currency: String, amount: Double, exchangeRate: Double,
         category: String = "Other", startDate: Date, isActive: Bool = true) {
        self.id = UUID()
        self.title = title
        self.currency = currency
        self.amount = amount
        self.exchangeRate = exchangeRate
        self.category = category
        self.startDate = startDate
        self.isActive = isActive
    }
}
