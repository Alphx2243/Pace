import XCTest
#if SWIFT_PACKAGE
@testable import PaceDomain
#else
@testable import Pace
#endif

final class FinancePerformanceTests: XCTestCase {
    func testAggregationClock() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let transactions = (0..<1000).map { Transaction(title: "Item \($0)", amount: Decimal($0 % 100 + 1), type: $0.isMultiple(of: 5) ? .income : .expense, category: .food, date: now) }
        let engine = FinanceEngine(now: now)
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()]) { XCTAssertEqual(engine.monthlyTotals(transactions, month: now).income > 0, true) }
    }
    func testCommitmentClock() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let commitments = (0..<100).map { Commitment(title: "Bill \($0)", amount: 20, dueDate: now, recurrence: .once) }
        let engine = FinanceEngine(now: now)
        let profile = AccountProfile(openingBalance: 10000, openingDate: now.addingTimeInterval(-86400), nextPayday: now.addingTimeInterval(864000))
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()]) { XCTAssertEqual(engine.safeToSpend(profile: profile, transactions: [], commitments: commitments).commitments, 2000) }
    }
}
