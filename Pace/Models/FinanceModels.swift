import Foundation

enum EntryType: String, CaseIterable, Identifiable, Codable { case expense, income; var id: String { rawValue } }
enum Category: String, CaseIterable, Identifiable, Codable {
    case food, shopping, transport, entertainment, bills, healthcare, education, salary, freelance, investments, other
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .food: "fork.knife"
        case .shopping: "bag"
        case .transport: "tram"
        case .entertainment: "sparkles.tv"
        case .bills: "bolt"
        case .healthcare: "cross.case"
        case .education: "book"
        case .salary: "building.2"
        case .freelance: "laptopcomputer"
        case .investments: "chart.line.uptrend.xyaxis"
        case .other: "circle.grid.2x2"
        }
    }
    static func options(for type: EntryType) -> [Category] {
        type == .income ? [.salary, .freelance, .investments, .other] : [.food, .shopping, .transport, .entertainment, .bills, .healthcare, .education, .other]
    }
}
enum Recurrence: String, CaseIterable, Identifiable, Codable { case once, weekly, biweekly, monthly, yearly; var id: String { rawValue }; var title: String { rawValue.capitalized } }

struct AccountProfile: Equatable {
    var openingBalance: Decimal = 0
    var openingDate: Date = .now
    var currency: String = "INR"
    var nextPayday: Date?
    var savingsReserve: Decimal = 0
    var expectedIncome: Decimal = 0
    var isDemo = false
}
struct Transaction: Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var amount: Decimal
    var type: EntryType
    var category: Category
    var date: Date
    var note: String = ""
}
struct Commitment: Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var amount: Decimal
    var dueDate: Date
    var recurrence: Recurrence
    var category: Category = .bills
    var isActive = true
    var paidDates: Set<Date> = []
}
struct DueOccurrence: Identifiable {
    var id: String { "\(commitment.id)-\(date.timeIntervalSince1970)" }
    let commitment: Commitment
    let date: Date
}
struct SafeToSpend {
    let balance: Decimal
    let commitments: Decimal
    let reserve: Decimal
    let discretionary: Decimal
    let daily: Decimal?
    let days: Int?
    let occurrences: [DueOccurrence]
}
struct CashflowEvent: Identifiable {
    enum Kind { case commitment, income, payday, savings }
    let id: String
    let title: String
    let date: Date
    let amount: Decimal
    let kind: Kind
    let projectedBalance: Decimal
}
