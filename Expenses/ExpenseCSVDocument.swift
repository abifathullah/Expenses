import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// A snapshot of selected expenses, ready to pass to SwiftUI's `fileExporter`.
///
/// Create the document when the user requests an export, then present it with:
///
///     .fileExporter(isPresented: $showExporter, document: csvDocument,
///                   contentType: .commaSeparatedText, defaultFilename: "expenses") { result in
///         // Handle success or failure.
///     }
///
/// Set `csvDocument` to `try ExpenseCSVDocument(expenses: selectedExpenses)` first.
/// Handle the thrown error before presenting the exporter. The caller owns the
/// selection and the optional document and presentation state.
struct ExpenseCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }

    private let data: Data

    /// Preserves input order. Dates are ISO 8601 instants in UTC; MYR is amount / rate.
    /// Throws if an amount, rate, or conversion is invalid instead of exporting
    /// an incorrect or non-finite value.
    init(expenses: [Expense]) throws {
        let formatter = ISO8601DateFormatter()
        var rows = ["Date,Title,Category,Original Currency,Amount,Rate,MYR Conversion"]

        for expense in expenses {
            let amount = expense.amount
            let rate = expense.exchangeRate
            let myr = amount / rate
            guard amount.isFinite, rate.isFinite, rate > 0, myr.isFinite else {
                throw ExportError.invalidConversion(expenseTitle: expense.title)
            }
            let fields = [
                Self.textField(formatter.string(from: expense.date)),
                Self.textField(expense.title),
                Self.textField(expense.category),
                Self.textField(expense.currency),
                String(amount),
                String(rate),
                String(myr)
            ]
            rows.append(fields.joined(separator: ","))
        }
        data = Data((rows.joined(separator: "\r\n") + "\r\n").utf8)
    }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }

    enum ExportError: LocalizedError {
        case invalidConversion(expenseTitle: String)

        var errorDescription: String? {
            switch self {
            case .invalidConversion(let title):
                return "Cannot export \(title): the amount or exchange rate is invalid."
            }
        }
    }

    private static func textField(_ value: String) -> String {
        // Spreadsheet applications can interpret formula markers after whitespace.
        let firstNonWhitespace = value.unicodeScalars.first { !CharacterSet.whitespacesAndNewlines.contains($0) }
        let startsWithControl = value.hasPrefix("\t") || value.hasPrefix("\r") || value.hasPrefix("\n")
        let isFormula = firstNonWhitespace.map { "=+-@".unicodeScalars.contains($0) } ?? false
        let safe = (startsWithControl || isFormula) ? "'" + value : value
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
