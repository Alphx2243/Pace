import Charts
import SwiftUI

struct CashflowView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var selected: CashflowEvent?
    @State private var listMode = false
    var body: some View {
        NavigationStack {
            PacePage {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Cashflow river").font(.system(size: 42, design: .serif)).padding(.top, 24)
                    Text("A 30 day projection. Future income and bills are estimates, not a guaranteed balance.").foregroundStyle(.secondary)
                    Toggle("Accessible list", isOn: $listMode).font(.subheadline)
                    NavigationLink("Manage commitments  →") { CommitmentsView() }.font(.headline).accessibilityIdentifier("manageCommitments")
                    if store.events.isEmpty { ContentUnavailableView("The river is quiet", systemImage: "water.waves", description: Text("Add commitments or set a payday to see the flow.")) }
                    if !listMode {
                        RiverPath(events: store.events, currency: store.profile?.currency ?? "INR", selected: $selected)
                    } else {
                        ForEach(store.events) { event in
                            Button { selected = event } label: { EventRow(event: event, currency: store.profile?.currency ?? "INR") }.buttonStyle(.plain)
                        }
                    }
                }
            }.navigationBarHidden(true).sheet(item: $selected) { event in
                VStack(alignment: .leading, spacing: 16) {
                    SectionEyebrow(title: "Projected event")
                    Text(event.title).font(.system(size: 35, design: .serif))
                    Text(event.date, format: .dateTime.weekday().month().day())
                    MoneyText(value: event.amount, currency: store.profile?.currency ?? "INR")
                    Divider()
                    Text("Projected balance after event")
                    MoneyText(value: event.projectedBalance, currency: store.profile?.currency ?? "INR", size: 25)
                    Text("Projection assumes all listed events occur as planned.").font(.footnote).foregroundStyle(.secondary)
                }.padding(30).presentationDetents([.medium])
            }
        }
    }
}

struct EventRow: View {
    let event: CashflowEvent; let currency: String
    var body: some View {
        HStack(spacing: 16) {
            VStack { Circle().fill(event.amount < 0 ? PaceStyle.coral : PaceStyle.lime).frame(width: 15, height: 15); Rectangle().fill(PaceStyle.sage).frame(width: 1, height: 52) }
            VStack(alignment: .leading, spacing: 4) {
                Text(event.date, format: .dateTime.month(.abbreviated).day()).font(.caption).foregroundStyle(.secondary)
                Text(event.title).font(.headline)
                Text("Projected \(event.projectedBalance.formatted(.currency(code: currency)))").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            MoneyText(value: event.amount, currency: currency, size: 16)
        }.accessibilityElement(children: .combine)
    }
}

struct RiverPath: View {
    let events: [CashflowEvent]
    let currency: String
    @Binding var selected: CashflowEvent?
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                HStack(spacing: 0) {
                    if index.isMultiple(of: 2) { row(event, leading: true); Spacer() }
                    else { Spacer(); row(event, leading: false) }
                }.frame(height: 110)
            }
        }.overlay(alignment: .center) {
            GeometryReader { proxy in
                Path { path in
                    path.move(to: CGPoint(x: proxy.size.width / 2, y: 0))
                    for index in 0..<max(1, events.count) {
                        let y = CGFloat(index) * 110 + 55
                        let x = proxy.size.width / 2 + (index.isMultiple(of: 2) ? -15.0 : 15.0)
                        path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: proxy.size.width / 2, y: y - 30))
                    }
                }.stroke(PaceStyle.sage.opacity(0.6), lineWidth: 2)
            }.allowsHitTesting(false)
        }
    }
    private func row(_ event: CashflowEvent, leading: Bool) -> some View {
        Button { selected = event } label: {
            VStack(alignment: leading ? .leading : .trailing, spacing: 4) {
                Text(event.date, format: .dateTime.month(.abbreviated).day()).font(.caption).foregroundStyle(.secondary)
                Text(event.title).font(.headline)
                MoneyText(value: event.amount, currency: currency, size: 18)
            }.padding(14).frame(maxWidth: 180, alignment: leading ? .leading : .trailing)
                .background(event.amount < 0 ? PaceStyle.coral.opacity(0.16) : PaceStyle.lime.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
        }.buttonStyle(.plain)
    }
}

struct PurchaseSimulatorView: View {
    @EnvironmentObject private var store: PaceStore
    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var confirm = false
    var body: some View {
        NavigationStack {
            PacePage {
                if let base = store.result, let profile = store.profile {
                    let purchase = max(0, Decimal(string: amount) ?? 0)
                    let after = store.engine.simulate(purchase, result: base)
                    let lowestProjection = store.engine.lowestProjectedBalance(after: purchase, currentBalance: base.balance, events: store.events)
                    VStack(alignment: .leading, spacing: 15) {
                        SectionEyebrow(title: "Purchase ripple")
                        Text("What if you bought it?").font(.system(size: 30, design: .serif))
                        TextField("Enter an amount", text: $amount).keyboardType(.decimalPad).font(.system(size: 32, weight: .medium, design: .rounded)).accessibilityIdentifier("simulationAmount")
                        HStack { ForEach([500, 2000, 5000], id: \.self) { value in
                            Button(Decimal(value).formatted(.currency(code: profile.currency))) { amount = String(value) }
                                .font(.subheadline.bold()).padding(.horizontal, 10).padding(.vertical, 8)
                                .background(PaceStyle.sage.opacity(0.2), in: Capsule())
                                .accessibilityIdentifier("samplePurchase\(value)")
                        } }
                        PaceDial(result: after, currency: profile.currency, diameter: 220).frame(maxWidth: .infinity)
                        BreakdownLine(title: "Current balance", value: base.balance, currency: profile.currency)
                        BreakdownLine(title: "Hypothetical purchase", value: -purchase, currency: profile.currency)
                        BreakdownLine(title: "Remaining safe to spend", value: after.discretionary, currency: profile.currency)
                        if let daily = after.daily { BreakdownLine(title: "New daily pace", value: daily, currency: profile.currency) }
                        BreakdownLine(title: "Lowest 30-day projection", value: lowestProjection, currency: profile.currency)
                        if after.discretionary < 0 { Label("This purchase creates a shortfall against planned commitments and savings.", systemImage: "exclamationmark.triangle").foregroundStyle(PaceStyle.coral) }
                        if lowestProjection < 0 { Label("Projected balance may fall below zero.", systemImage: "exclamationmark.triangle").foregroundStyle(PaceStyle.coral) }
                        Text("Simulation only. No transaction is saved unless you choose to record it.").font(.footnote).foregroundStyle(.secondary)
                        Button("Record as expense") { confirm = true }.buttonStyle(PaceButtonStyle()).disabled(purchase <= 0).accessibilityIdentifier("recordPurchase")
                    }.padding(.top, 26)
                    .confirmationDialog("Record this purchase as an expense?", isPresented: $confirm) {
                        Button("Record expense") { store.save(Transaction(title: "Purchase", amount: purchase, type: .expense, category: .shopping, date: .now)); dismiss() }
                    }
                }
            }.navigationTitle("Plan a purchase").navigationBarTitleDisplayMode(.inline).toolbar { Button("Close") { dismiss() } }
        }
    }
}

struct InsightsView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var month = Date()
    @State private var selectedTrendIndex: Int?
    @State private var selectedCategory: Category?
    @State private var selectedFlow: String?
    private struct MonthPoint: Identifiable {
        let index: Int
        let date: Date
        let label: String
        let amount: Decimal
        let spending: Double
        var id: Int { index }
    }
    private var trend: [MonthPoint] {
        let calendar = Calendar.current
        return (0..<6).compactMap { index in
            guard let date = calendar.date(byAdding: .month, value: index - 5, to: .now) else { return nil }
            let expense = store.engine.monthlyTotals(store.transactions, month: date).expense
            return MonthPoint(index: index, date: date, label: date.formatted(.dateTime.month(.abbreviated)), amount: expense, spending: NSDecimalNumber(decimal: expense).doubleValue)
        }
    }
    private var currency: String { store.profile?.currency ?? "INR" }
    private var monthExpenses: [Transaction] {
        store.transactions.filter { $0.type == .expense && Calendar.current.isDate($0.date, equalTo: month, toGranularity: .month) }
    }
    private func planned(in month: Date) -> Decimal {
        guard let interval = Calendar.current.dateInterval(of: .month, for: month) else { return 0 }
        return FinanceEngine(now: interval.start)
            .occurrences(store.commitments, through: interval.end.addingTimeInterval(-1))
            .filter { $0.date >= interval.start }
            .reduce(Decimal.zero) { $0 + $1.commitment.amount }
    }
    var body: some View {
        NavigationStack {
            PacePage {
                let totals = store.engine.monthlyTotals(store.transactions, month: month)
                let previousMonth = Calendar.current.date(byAdding: .month, value: -1, to: month) ?? month
                let previous = store.engine.monthlyTotals(store.transactions, month: previousMonth).expense
                VStack(alignment: .leading, spacing: 22) {
                    Text("Spending terrain").font(.system(size: 34, design: .serif)).minimumScaleFactor(0.8).lineLimit(1).padding(.top, 24)
                    DatePicker("Month", selection: $month, displayedComponents: .date).datePickerStyle(.compact)
                    HStack { MetricBlock(title: "Income", amount: totals.income, currency: currency); MetricBlock(title: "Spent", amount: totals.expense, currency: currency) }
                    MetricBlock(title: "Net cashflow", amount: totals.income - totals.expense, currency: currency)
                    SectionEyebrow(title: "Six-month spending trend")
                    Chart(trend) { point in
                        BarMark(x: .value("Month", point.index), y: .value("Spending", point.spending), width: .fixed(32))
                            .foregroundStyle(selectedTrendIndex == nil || selectedTrendIndex == point.index ? PaceStyle.lime : PaceStyle.sage.opacity(0.45))
                    }
                    .chartXAxis { AxisMarks(values: trend.map(\.index)) { value in
                        AxisValueLabel { if let index = value.as(Int.self), trend.indices.contains(index) { Text(trend[index].label) } }
                    } }
                    .chartXSelection(value: $selectedTrendIndex)
                    .chartXScale(domain: -1...6)
                    .frame(height: 180)
                    .accessibilityLabel("Monthly spending trend. Select a month to inspect it.")
                    .accessibilityIdentifier("spendingTrend")
                    Text(selectedTrendIndex.flatMap { index in trend.first { $0.index == index } }.map { "\($0.date.formatted(.dateTime.month(.wide).year())) · \($0.amount.formatted(.currency(code: currency))) spent" } ?? "Touch a bar to explore a month.")
                        .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        .accessibilityIdentifier("selectedTrendDetail")
                    if totals.income == 0 && totals.expense == 0 {
                        ContentUnavailableView("No activity this month", systemImage: "chart.bar", description: Text("Select a bar below or add a transaction."))
                    } else {
                        SectionEyebrow(title: "Income vs expenditure")
                        Chart {
                            BarMark(x: .value("Type", "Income"), y: .value("Amount", NSDecimalNumber(decimal: totals.income).doubleValue))
                                .foregroundStyle(PaceStyle.lime.opacity(selectedFlow == nil || selectedFlow == "Income" ? 1 : 0.35))
                            BarMark(x: .value("Type", "Spending"), y: .value("Amount", NSDecimalNumber(decimal: totals.expense).doubleValue))
                                .foregroundStyle(PaceStyle.coral.opacity(selectedFlow == nil || selectedFlow == "Spending" ? 1 : 0.35))
                        }
                        .chartXSelection(value: $selectedFlow)
                        .frame(height: 160)
                        .accessibilityLabel("Income and spending comparison. Select a bar to inspect it.")
                        Text(selectedFlow.map { "\($0) · \(($0 == "Income" ? totals.income : totals.expense).formatted(.currency(code: currency)))" } ?? "Touch a bar to inspect the total.")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        Text(previous > 0 ? "\(abs(totals.expense - previous).formatted(.currency(code: currency))) \(totals.expense < previous ? "less" : "more") than last month." : "Add last month's activity to compare spending behavior.")
                            .font(.footnote).foregroundStyle(.secondary)
                        HStack { MetricBlock(title: "Planned commitments", amount: planned(in: month), currency: currency); MetricBlock(title: "Actual spending", amount: totals.expense, currency: currency) }
                        SectionEyebrow(title: "Category terrain")
                        ForEach(totals.categories.sorted { $0.value > $1.value }, id: \.key) { category, value in
                            Button { withAnimation(.snappy) { selectedCategory = selectedCategory == category ? nil : category } } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack { Label(category.title, systemImage: category.symbol); Spacer(); MoneyText(value: value, currency: currency, size: 16) }
                                    GeometryReader { proxy in RoundedRectangle(cornerRadius: 5).fill(selectedCategory == category ? PaceStyle.coral : PaceStyle.lime).frame(width: max(8, proxy.size.width * CGFloat(NSDecimalNumber(decimal: value / max(1, totals.expense)).doubleValue)), height: 12) }.frame(height: 12)
                                }.padding(12).background(selectedCategory == category ? PaceStyle.sage.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 14))
                            }.buttonStyle(.plain).accessibilityIdentifier("category\(category.rawValue)")
                        }
                        if let selectedCategory, let selectedAmount = totals.categories[selectedCategory] {
                            VStack(alignment: .leading, spacing: 12) {
                                SectionEyebrow(title: "\(selectedCategory.title) details")
                                Text("\(monthExpenses.filter { $0.category == selectedCategory }.count) transactions · \(selectedAmount.formatted(.currency(code: currency)))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                                ForEach(monthExpenses.filter { $0.category == selectedCategory }) { transaction in
                                    TransactionRow(transaction: transaction, currency: currency)
                                }
                            }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                                .background(PaceStyle.sage.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
                        }
                    }
                }
            }.navigationBarHidden(true)
                .onChange(of: selectedTrendIndex) { _, index in
                    if let index, let point = trend.first(where: { $0.index == index }) { month = point.date }
                }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var confirmReset = false
    var body: some View {
        NavigationStack {
            PacePage {
                VStack(alignment: .leading, spacing: 25) {
                    Text("Settings").font(.system(size: 42, design: .serif)).padding(.top, 24)
                    if let profile = store.profile {
                        NavigationLink("Account & payday  →") { AccountEditor(profile: profile) }.font(.headline)
                        Picker("Currency", selection: Binding(get: { profile.currency }, set: { var copy = profile; copy.currency = $0; store.save(copy) })) { ForEach(["INR", "USD", "EUR", "GBP", "PLN", "AED"], id: \.self) { Text($0) } }
                        Text("Currency changes formatting only. No conversion is performed.").font(.footnote).foregroundStyle(.secondary)
                        Picker("Appearance", selection: Binding(get: { store.appearance }, set: { store.setAppearance($0) })) { Text("System").tag(0); Text("Light").tag(1); Text("Dark").tag(2) }.accessibilityIdentifier("appearancePicker")
                        if profile.isDemo {
                            SectionEyebrow(title: "Sample data")
                            Text("This account started with sample entries. Changes you make stay on this device.").font(.footnote).foregroundStyle(.secondary)
                            Button("Restore sample data") { confirmReset = true }.accessibilityIdentifier("resetSample")
                        }
                        SectionEyebrow(title: "About Pace")
                        Text("Pace is a local planning tool. Figures are estimates based on your entries, not financial advice. Your information stays on this device.").foregroundStyle(.secondary)
                    }
                }
            }.navigationBarHidden(true).confirmationDialog("Replace all current entries with sample data?", isPresented: $confirmReset) { Button("Restore sample data", role: .destructive) { store.resetDemo() } }
        }
    }
}

struct AccountEditor: View {
    @EnvironmentObject private var store: PaceStore
    @Environment(\.dismiss) private var dismiss
    let profile: AccountProfile
    @State private var balance = ""
    @State private var reserve = ""
    @State private var income = ""
    @State private var openingDate = Date()
    @State private var payday = Date()
    @State private var hasPayday = false
    var body: some View {
        Form {
            TextField("Opening balance", text: $balance).keyboardType(.decimalPad)
            DatePicker("Opening date", selection: $openingDate, displayedComponents: .date)
            TextField("Savings reserve", text: $reserve).keyboardType(.decimalPad)
            Toggle("Set payday", isOn: $hasPayday)
            if hasPayday { DatePicker("Next payday", selection: $payday, displayedComponents: .date); TextField("Expected income", text: $income).keyboardType(.decimalPad) }
            Text("Expected income affects projections only, until recorded as a transaction.").font(.footnote)
        }.navigationTitle("Account")
            .toolbar { Button("Save") { var copy = profile; copy.openingBalance = Decimal(string: balance) ?? 0; copy.openingDate = openingDate; copy.savingsReserve = Decimal(string: reserve) ?? 0; copy.nextPayday = hasPayday ? payday : nil; copy.expectedIncome = Decimal(string: income) ?? 0; store.save(copy); dismiss() } }
            .onAppear { balance = "\(profile.openingBalance)"; reserve = "\(profile.savingsReserve)"; income = "\(profile.expectedIncome)"; openingDate = profile.openingDate; payday = profile.nextPayday ?? .now; hasPayday = profile.nextPayday != nil }
    }
}
