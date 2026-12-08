import Combine
import Foundation

@MainActor final class PaceStore: ObservableObject {
    @Published private(set) var profile: AccountProfile?
    @Published private(set) var transactions: [Transaction] = []
    @Published private(set) var commitments: [Commitment] = []
    @Published var errorMessage: String?
    @Published var appearance = 0
    private let repository: FinanceRepository

    init(repository: FinanceRepository) {
        self.repository = repository
        appearance = UserDefaults.standard.integer(forKey: "appearance")
        reload()
    }
    var engine: FinanceEngine { FinanceEngine() }
    var result: SafeToSpend? {
        guard let profile else { return nil }
        return engine.safeToSpend(profile: profile, transactions: transactions, commitments: commitments)
    }
    var events: [CashflowEvent] {
        guard let profile else { return [] }
        return engine.timeline(profile: profile, transactions: transactions, commitments: commitments)
    }
    func reload() {
        do { (profile, transactions, commitments) = try repository.load() }
        catch { errorMessage = error.localizedDescription }
    }
    func save(_ value: AccountProfile) {
        do { try repository.save(value); reload() } catch { errorMessage = error.localizedDescription }
    }
    func save(_ value: Transaction) {
        guard value.amount > 0, !value.title.trimmingCharacters(in: .whitespaces).isEmpty else { errorMessage = "Enter a title and positive amount."; return }
        do { try repository.save(value); reload() } catch { errorMessage = error.localizedDescription }
    }
    func save(_ value: Commitment) {
        guard value.amount > 0, !value.title.trimmingCharacters(in: .whitespaces).isEmpty else { errorMessage = "Enter a title and positive amount."; return }
        do { try repository.save(value); reload() } catch { errorMessage = error.localizedDescription }
    }
    func delete(_ value: Transaction) { do { try repository.delete("TransactionRecord", id: value.id); reload() } catch { errorMessage = error.localizedDescription } }
    func delete(_ value: Commitment) { do { try repository.delete("CommitmentRecord", id: value.id); reload() } catch { errorMessage = error.localizedDescription } }
    func pay(_ value: Commitment, on date: Date) {
        var copy = value
        copy.paidDates.insert(Calendar.current.startOfDay(for: date))
        save(copy)
    }
    func setAppearance(_ value: Int) { appearance = value; UserDefaults.standard.set(value, forKey: "appearance") }
    func resetDemo() {
        guard profile?.isDemo == true else { return }
        do { try repository.reset(); seedDemo() } catch { errorMessage = error.localizedDescription }
    }
    func seedDemo() {
        guard profile == nil || profile?.isDemo == true else { return }
        let calendar = Calendar.current
        let now = Date()
        let opening = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        let payday = calendar.date(byAdding: .day, value: 10, to: now) ?? now
        save(AccountProfile(openingBalance: 0, openingDate: opening, currency: "INR", nextPayday: payday, savingsReserve: 5000, expectedIncome: 42000, isDemo: true))
        guard transactions.isEmpty && commitments.isEmpty else { return }
        let salaryOffset = -min(5, calendar.component(.day, from: now) - 1)
        let entries: [(String, Decimal, EntryType, Category, Int)] = [("Salary", 42000, .income, .salary, salaryOffset), ("Home essentials", 8150, .expense, .shopping, -12), ("Groceries", 2400, .expense, .food, -3), ("Metro pass", 800, .expense, .transport, -2), ("Coffee & lunch", 650, .expense, .food, -1)]
        for entry in entries { save(Transaction(title: entry.0, amount: entry.1, type: entry.2, category: entry.3, date: calendar.date(byAdding: .day, value: entry.4, to: now) ?? now)) }
        for (name, amount, offset, recurrence) in [("Rent", Decimal(8000), 4, Recurrence.monthly), ("Electricity", Decimal(2000), 7, Recurrence.monthly), ("Music", Decimal(299), 9, Recurrence.monthly)] {
            save(Commitment(title: name, amount: amount, dueDate: calendar.date(byAdding: .day, value: offset, to: now) ?? now, recurrence: recurrence))
        }
    }
}
