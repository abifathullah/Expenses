//
//  Item.swift
//  Expenses
//
//  Created by Abi Fathullah Abdullah on 02/10/2025.
//

import Foundation
import SwiftData

@Model
final class Expense {
    var id: UUID
    var title: String
    var currency: String
    var amount: Double
    var exchangeRate: Double
    var date: Date
    var timestamp: Date
    var category: String = "Other"

    init(title: String, currency: String, amount: Double, exchangeRate: Double, date: Date, timestamp: Date) {
        self.id = UUID()
        self.title = title
        self.currency = currency
        self.amount = amount
        self.exchangeRate = exchangeRate
        self.date = date
        self.timestamp = timestamp
    }
}
