# Pace architecture

Pace is an offline SwiftUI iOS application. `PaceStore` is the MVVM state owner: views read its published values and send user actions to it. `FinanceRepository` owns Core Data reads and writes; `FinanceEngine` is a Foundation-only domain service shared by the iOS target and macOS test/benchmark targets.

```mermaid
flowchart LR
  Views[SwiftUI screens] --> Store[PaceStore / MVVM]
  Store --> Engine[FinanceEngine]
  Store --> Repo[FinanceRepository]
  Repo --> CoreData[(Local Core Data)]
```

## Financial rules

The current balance equals opening balance plus posted income minus posted expenses whose calendar date is from the opening date through today, inclusive. Future-dated entries do not affect today’s balance. Currency is a formatting preference; Pace never converts amounts. Safe to spend equals current balance minus unpaid commitments and savings reserve. Expected payday income appears in the 30-day projection only. A negative result remains visible as a shortfall.

The calculation horizon includes today and payday. One-time unpaid commitments overdue before today remain outstanding. Recurrence expansion is anchored to the original due date: Jan 31 becomes Feb 29 and Mar 31 in a leap year; Feb 29 yearly becomes Feb 28 in ordinary years and Feb 29 in the next leap year. Paid dates are stored per occurrence so a recurring series can continue without double deduction. The daily divisor is calendar days from today's start to payday's start. A missing, past, or today payday yields no daily value.

## Persistence and dependency injection

Core Data has programmatic entities for profiles, transactions and commitments. Monetary attributes use `NSDecimalNumber`; the domain uses `Decimal`. The repository can be initialized with an in-memory store or explicit URL for deterministic tests. Its fetches sort transactions and commitments and use a batch size of 100. Writes save the context and surface failures through `PaceStore.errorMessage`. The app injects the store through SwiftUI's environment. Tests inject `Calendar`, `now`, and repository storage.

The purchase simulator calls the pure `FinanceEngine.simulate` function and calculates the lowest projected 30-day balance after the hypothetical outflow. It does not write to Core Data. The distinct “Record as expense” action asks for confirmation and then creates a transaction.
