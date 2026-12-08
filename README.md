# Pace

**Know what you can spend. Before you spend it.**

Pace is a iOS cashflow planner. It calculates what remains after unpaid commitments and a savings reserve, then turns that into a daily pace until payday. The app also lets you explore a hypothetical purchase without silently recording an expense.

## What is built

- Guided manual setup and optional, resettable sample data.
- Dashboard with an animated Pace Dial, current balance, daily pace, upcoming commitments and recent activity.
- Transaction CRUD with search, type/category filtering and date ordering.
- One-time, weekly, biweekly, monthly and yearly commitments with per-occurrence payment tracking.
- 30-day Cashflow River projection with an accessible list alternative.
- Purchase Ripple simulation showing updated daily pace and the lowest projected 30-day balance, with a separate confirmation to record an actual expense.
- Swift Charts income/spending and selectable six-month trends, planned-versus-actual commitments, and category drilldowns, plus currency and appearance settings.

Financial amounts use `Decimal`. Core Data stays on device. Currency selection changes display formatting only. Forecasts are estimates based on manually entered events, not financial advice.

## Architecture

```mermaid
flowchart LR
  SwiftUI --> PaceStore[MVVM PaceStore]
  PaceStore --> Engine[Decimal FinanceEngine]
  PaceStore --> Repository[Core Data repository]
  Repository --> Disk[(Local store)]
```

See [ARCHITECTURE.md](ARCHITECTURE.md) for date inclusion, recurrence, persistence and data flow rules. The current balance is derived from opening balance and posted transactions. Expected income is used only in projected cashflow.

## Run

Open `Pace.xcodeproj` in Xcode 27.2 or newer, choose the `Pace` scheme and an iOS 17+ simulator, then Run. No paid service, credential or package dependency is needed. The project uses Swift, SwiftUI, Combine (`PaceStore` published state), Core Data, Swift Charts, XCTest and XCUITest.

## Verified state

- Xcode Simulator SDK app build and `build-for-testing` succeeded.
- 32 macOS Release XCTest tests passed. The iPhone 17 Pro iOS 27.2 simulator passed 32 XCTest and 5 UI tests, including ten measured app launches; zero failures or skips. A separate Insights category drilldown UI test also passed.
- Release host benchmarks were measured on an Apple M5 Mac; see [BENCHMARKS.md](BENCHMARKS.md).

| Onboarding | Dashboard | Purchase ripple |
|---|---|---|
| ![Pace onboarding](screenshots/01-onboarding.png) | ![Pace dashboard](screenshots/02-dashboard.png) | ![Pace purchase simulator](screenshots/03-purchase-ripple.png) |