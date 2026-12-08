import Foundation
import XCTest
#if SWIFT_PACKAGE
@testable import PaceDomain
#else
@testable import Pace
#endif

final class FinanceEngineTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d))! }
    private var today: Date { date(2024, 1, 31) }
    private var engine: FinanceEngine { FinanceEngine(calendar: calendar, now: today) }
    private func profile(_ payday: Date? = nil, reserve: Decimal = 5000) -> AccountProfile { AccountProfile(openingBalance: 30000, openingDate: date(2024, 1, 1), nextPayday: payday ?? date(2024, 2, 10), savingsReserve: reserve, expectedIncome: 90000) }
    private func due(_ amount: Decimal, date: Date? = nil, recurrence: Recurrence = .once) -> Commitment { Commitment(title: "Bill", amount: amount, dueDate: date ?? today, recurrence: recurrence) }

    func testSafeToSpendAndDailyPace() {
        let result = engine.safeToSpend(profile: profile(), transactions: [], commitments: [due(8000), due(2000)])
        XCTAssertEqual(result.balance, 30000); XCTAssertEqual(result.commitments, 10000)
        XCTAssertEqual(result.discretionary, 15000); XCTAssertEqual(result.days, 10); XCTAssertEqual(result.daily, 1500)
    }
    func testNegativeDiscretionary() { XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: [due(35000)]).discretionary, -10000) }
    func testPaydayTodayAvoidsDivisionByZero() { let result = engine.safeToSpend(profile: profile(today), transactions: [], commitments: []); XCTAssertEqual(result.days, 0); XCTAssertNil(result.daily) }
    func testPastPaydayAvoidsDivisionByZero() { XCTAssertNil(engine.safeToSpend(profile: profile(date(2024, 1, 30)), transactions: [], commitments: []).daily) }
    func testMissingPayday() { var value = profile(); value.nextPayday = nil; let result = engine.safeToSpend(profile: value, transactions: [], commitments: [due(2000)]); XCTAssertNil(result.daily); XCTAssertEqual(result.discretionary, 23000) }
    func testSavingsReserve() { XCTAssertEqual(engine.safeToSpend(profile: profile(reserve: 8000), transactions: [], commitments: []).discretionary, 22000) }
    func testOverdueUnpaidAndPaid() { var bill = due(1000, date: date(2024, 1, 25)); XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: [bill]).commitments, 1000); bill.paidDates.insert(date(2024, 1, 25)); XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: [bill]).commitments, 0) }
    func testExpectedIncomeExcluded() { XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: []).balance, 30000) }
    func testWeeklyAndBiweekly() { XCTAssertEqual(engine.occurrences([due(1, date: today, recurrence: .weekly)], through: date(2024, 2, 15)).count, 3); XCTAssertEqual(engine.occurrences([due(1, date: today, recurrence: .biweekly)], through: date(2024, 2, 28)).count, 3) }
    func testMonthlyMonthEnd() { let dates = engine.occurrences([due(1, date: today, recurrence: .monthly)], through: date(2024, 3, 31)).map(\.date); XCTAssertEqual(dates, [date(2024, 1, 31), date(2024, 2, 29), date(2024, 3, 31)]) }
    func testYearlyLeapDay() { let value = FinanceEngine(calendar: calendar, now: date(2024, 2, 29)); let dates = value.occurrences([due(1, date: date(2024, 2, 29), recurrence: .yearly)], through: date(2028, 3, 1)).map(\.date); XCTAssertEqual(dates.count, 5); XCTAssertEqual(dates.last, date(2028, 2, 29)) }
    func testPaidOccurrenceDoesNotDeductTwice() { var bill = due(1000, recurrence: .weekly); bill.paidDates.insert(today); let result = engine.safeToSpend(profile: profile(), transactions: [], commitments: [bill]); XCTAssertEqual(result.commitments, 1000) }
    func testIncomeAndExpenseBalance() { let entries = [Transaction(title: "Income", amount: 1000, type: .income, category: .salary, date: today), Transaction(title: "Expense", amount: 300, type: .expense, category: .food, date: today)]; XCTAssertEqual(engine.balance(profile: profile(), transactions: entries), 30700) }
    func testOpeningDayTransactionCountsRegardlessOfTime() {
        var account = profile(); account.openingDate = date(2024, 1, 31).addingTimeInterval(18 * 3600)
        let entry = Transaction(title: "Breakfast", amount: 100, type: .expense, category: .food, date: today)
        XCTAssertEqual(engine.balance(profile: account, transactions: [entry]), 29900)
    }
    func testFutureDatedTransactionDoesNotChangeTodayBalance() {
        let entry = Transaction(title: "Tomorrow", amount: 1000, type: .expense, category: .food, date: date(2024, 2, 1))
        XCTAssertEqual(engine.balance(profile: profile(), transactions: [entry]), 30000)
    }
    func testCommitmentDueOnPaydayIsIncluded() { XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: [due(123, date: date(2024, 2, 10))]).commitments, 123) }
    func testInactiveCommitmentIsExcluded() { var bill = due(123); bill.isActive = false; XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: [bill]).commitments, 0) }
    func testMonthlyRecurrenceInOrdinaryYear() { let dates = FinanceEngine(calendar: calendar, now: date(2025, 1, 31)).occurrences([due(1, date: date(2025, 1, 31), recurrence: .monthly)], through: date(2025, 3, 31)).map(\.date); XCTAssertEqual(dates, [date(2025, 1, 31), date(2025, 2, 28), date(2025, 3, 31)]) }
    func testPayingOneRecurringOccurrencePreservesNext() { var bill = due(100, recurrence: .weekly); bill.paidDates.insert(today); let dates = engine.occurrences([bill], through: date(2024, 2, 14)).map(\.date); XCTAssertEqual(dates, [date(2024, 2, 7), date(2024, 2, 14)]) }
    func testTransactionSearchIncludesNotes() { let entry = Transaction(title: "Market", amount: 10, type: .expense, category: .food, date: today, note: "weekly shop"); XCTAssertEqual(engine.filteredTransactions([entry], search: "SHOP").count, 1) }
    func testTransactionCombinedFilter() { let entries = [Transaction(title: "Target", amount: 1, type: .expense, category: .food, date: today), Transaction(title: "Target", amount: 1, type: .income, category: .salary, date: today), Transaction(title: "Target", amount: 1, type: .expense, category: .shopping, date: today)]; XCTAssertEqual(engine.filteredTransactions(entries, search: "target", type: .expense, category: .food).count, 1) }
    func testTransactionDateSort() { let older = Transaction(title: "Old", amount: 1, type: .expense, category: .food, date: date(2024, 1, 30)); let newer = Transaction(title: "New", amount: 1, type: .expense, category: .food, date: today); XCTAssertEqual(engine.filteredTransactions([older, newer]).map(\.title), ["New", "Old"]) }
    func testMonthlyAggregation() { let entries = [Transaction(title: "A", amount: 10, type: .expense, category: .food, date: today), Transaction(title: "B", amount: 20, type: .expense, category: .food, date: today), Transaction(title: "C", amount: 50, type: .income, category: .salary, date: today)]; let totals = engine.monthlyTotals(entries, month: today); XCTAssertEqual(totals.income, 50); XCTAssertEqual(totals.expense, 30); XCTAssertEqual(totals.categories[.food], 30) }
    func testSimulationNeverChangesInput() { let before = engine.safeToSpend(profile: profile(), transactions: [], commitments: []); let after = engine.simulate(5000, result: before); XCTAssertEqual(before.balance, 30000); XCTAssertEqual(after.balance, 25000); XCTAssertEqual(after.discretionary, 20000); XCTAssertEqual(after.daily, 2000) }
    func testSimulationShortfall() { let after = engine.simulate(40000, result: engine.safeToSpend(profile: profile(), transactions: [], commitments: [])); XCTAssertEqual(after.discretionary, -15000); XCTAssertEqual(after.balance, -10000) }
    func testPurchaseChangesProjectedMinimumWithoutChangingEvents() {
        let events = engine.timeline(profile: profile(), transactions: [], commitments: [due(1000)])
        let before = events.first?.projectedBalance
        XCTAssertEqual(engine.lowestProjectedBalance(after: 5000, currentBalance: 30000, events: events), 19000)
        XCTAssertEqual(events.first?.projectedBalance, before)
    }
    func testTimelineIncludesExpectedIncomeSeparately() { let events = engine.timeline(profile: profile(), transactions: [], commitments: [due(1000)]); XCTAssertEqual(events.last?.projectedBalance, 114000); XCTAssertEqual(engine.safeToSpend(profile: profile(), transactions: [], commitments: [due(1000)]).balance, 30000) }
}

@MainActor final class FinanceRepositoryTests: XCTestCase {
    func testTransactionCRUDAndBalanceRecalculation() throws {
        let repo = try FinanceRepository(inMemory: true)
        let start = Date(timeIntervalSince1970: 1000)
        try repo.save(AccountProfile(openingBalance: 100, openingDate: start))
        var item = Transaction(title: "Lunch", amount: 20, type: .expense, category: .food, date: start)
        try repo.save(item); XCTAssertEqual(try repo.load().1.count, 1)
        item.amount = 30; try repo.save(item)
        let loaded = try repo.load(); XCTAssertEqual(loaded.1.first?.amount, 30)
        XCTAssertEqual(FinanceEngine(now: start).balance(profile: loaded.0!, transactions: loaded.1), 70)
        try repo.delete("TransactionRecord", id: item.id); XCTAssertTrue(try repo.load().1.isEmpty)
    }
    func testCommitmentPersistenceAndPayment() throws {
        let repo = try FinanceRepository(inMemory: true)
        let day = Calendar.current.startOfDay(for: .now)
        var item = Commitment(title: "Rent", amount: 1000, dueDate: day, recurrence: .monthly)
        item.paidDates.insert(day); try repo.save(item)
        XCTAssertEqual(try repo.load().2.first?.paidDates, [day])
    }
    func testDiskPersistenceAcrossContainers() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pace-test-\(UUID().uuidString).sqlite")
        defer { for suffix in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: url.path + suffix) } }
        let first = try FinanceRepository(storeURL: url)
        try first.save(AccountProfile(openingBalance: 123, openingDate: .now))
        try first.save(Transaction(title: "Saved", amount: 23, type: .expense, category: .food, date: .now))
        let second = try FinanceRepository(storeURL: url)
        XCTAssertEqual(try second.load().0?.openingBalance, 123)
        XCTAssertEqual(try second.load().1.first?.title, "Saved")
    }
}
