//
//  CurrencyRate.swift
//  Expenses
//
//  Created by Abi Fathullah Abdullah on 02/10/2025.
//

import Foundation
import SwiftData

@Model
final class CurrencyRate {
    var id: UUID
    var code: String      // e.g., "MYR", "SGD", "THB"
    var rate: Double      // rate relative to base (MYR = 1.0)
    var isBase: Bool      // true for base currency (MYR)

    init(code: String, rate: Double, isBase: Bool = false) {
        self.id = UUID()
        self.code = code
        self.rate = rate
        self.isBase = isBase
    }
}

