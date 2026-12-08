import Foundation

struct FinanceEngine {
    let calendar: Calendar
    let now: Date

    init(calendar: Calendar = .current, now: Date = .now) { self.calendar = calendar; self.now = now }
    private func day(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    func balance(profile: AccountProfile, transactions: [Transaction]) -> Decimal {
        transactions.filter { day($0.date) >= day(profile.openingDate) && day($0.date) <= day(now) }.reduce(profile.openingBalance) {
            $0 + ($1.type == .income ? $1.amount : -$1.amount)
        }
    }

    func filteredTransactions(_ transactions: [Transaction], search: String = "", type: EntryType? = nil, category: Category? = nil) -> [Transaction] {
        transactions.filter {
            (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.note.localizedCaseInsensitiveContains(search)) &&
            (type == nil || $0.type == type) && (category == nil || $0.category == category)
        }.sorted { $0.date > $1.date }
    }

    // The horizon includes today and payday. Overdue unpaid occurrences stay outstanding.
    func occurrences(_ commitments: [Commitment], through end: Date) -> [DueOccurrence] {
        let start = day(now), limit = day(end)
        guard limit >= start else { return [] }
        var result: [DueOccurrence] = []
        for commitment in commitments where commitment.isActive {
            var due = day(commitment.dueDate)
            var steps = 0
            while due <= limit && steps < 10000 {
                if !commitment.paidDates.contains(due) { result.append(.init(commitment: commitment, date: due)) }
                guard commitment.recurrence != .once else { break }
                let next: Date?
                switch commitment.recurrence {
                case .weekly: next = calendar.date(byAdding: .day, value: 7, to: due)
                case .biweekly: next = calendar.date(byAdding: .day, value: 14, to: due)
                case .monthly, .yearly:
                    let component: Calendar.Component = commitment.recurrence == .monthly ? .month : .year
                    next = calendar.date(byAdding: component, value: steps + 1, to: day(commitment.dueDate))
                case .once: next = nil
                }
                guard let next, next > due else { break }
                due = next; steps += 1
            }
        }
        return result.sorted { $0.date < $1.date }
    }

    func safeToSpend(profile: AccountProfile, transactions: [Transaction], commitments: [Commitment]) -> SafeToSpend {
        let current = balance(profile: profile, transactions: transactions)
        guard let payday = profile.nextPayday else {
            let due = occurrences(commitments, through: now)
            let total = due.reduce(Decimal.zero) { $0 + $1.commitment.amount }
            return .init(balance: current, commitments: total, reserve: profile.savingsReserve, discretionary: current - total - profile.savingsReserve, daily: nil, days: nil, occurrences: due)
        }
        let due = occurrences(commitments, through: max(day(payday), day(now)))
        let total = due.reduce(Decimal.zero) { $0 + $1.commitment.amount }
        let discretionary = current - total - profile.savingsReserve
        let days = max(0, calendar.dateComponents([.day], from: day(now), to: day(payday)).day ?? 0)
        return .init(balance: current, commitments: total, reserve: profile.savingsReserve, discretionary: discretionary, daily: days > 0 ? discretionary / Decimal(days) : nil, days: days, occurrences: due)
    }

    func simulate(_ purchase: Decimal, result: SafeToSpend) -> SafeToSpend {
        let amount = max(0, purchase), remaining = result.discretionary - amount
        return .init(balance: result.balance - amount, commitments: result.commitments, reserve: result.reserve, discretionary: remaining, daily: result.days.flatMap { $0 > 0 ? remaining / Decimal($0) : nil }, days: result.days, occurrences: result.occurrences)
    }

    func lowestProjectedBalance(after purchase: Decimal, currentBalance: Decimal, events: [CashflowEvent]) -> Decimal {
        min(currentBalance, events.map(\.projectedBalance).min() ?? currentBalance) - max(0, purchase)
    }

    func timeline(profile: AccountProfile, transactions: [Transaction], commitments: [Commitment], days: Int = 30) -> [CashflowEvent] {
        guard let end = calendar.date(byAdding: .day, value: days, to: day(now)) else { return [] }
        var raw: [(String, String, Date, Decimal, CashflowEvent.Kind)] = occurrences(commitments, through: end)
            .map { ($0.id, $0.date < day(now) ? $0.commitment.title + " · overdue" : $0.commitment.title, max($0.date, day(now)), -$0.commitment.amount, .commitment) }
        if let payday = profile.nextPayday, day(payday) >= day(now), day(payday) <= end {
            raw.append(("payday", "Payday · expected", payday, profile.expectedIncome, .payday))
        }
        if profile.savingsReserve > 0 { raw.append(("reserve", "Savings reserve", now, -profile.savingsReserve, .savings)) }
        raw.sort { $0.2 < $1.2 }
        var projected = balance(profile: profile, transactions: transactions)
        return raw.map { event in
            projected += event.3
            return .init(id: event.0, title: event.1, date: event.2, amount: event.3, kind: event.4, projectedBalance: projected)
        }
    }

    func monthlyTotals(_ transactions: [Transaction], month: Date) -> (income: Decimal, expense: Decimal, categories: [Category: Decimal]) {
        let matching = transactions.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) && calendar.isDate($0.date, equalTo: month, toGranularity: .year) }
        var income: Decimal = 0, expense: Decimal = 0, categories: [Category: Decimal] = [:]
        for transaction in matching {
            if transaction.type == .income { income += transaction.amount }
            else { expense += transaction.amount; categories[transaction.category, default: 0] += transaction.amount }
        }
        return (income, expense, categories)
    }
}
