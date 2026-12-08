import SwiftUI

struct PacePage<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View { ScrollView { content.padding(.horizontal, 24).padding(.bottom, 36) }.background(PaceStyle.background(scheme)).foregroundStyle(PaceStyle.foreground(scheme)) }
}

struct OnboardingView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var manual = false
    @State private var currency = "INR"
    @State private var balance = ""
    @State private var reserve = ""
    @State private var openingDate = Date()
    @State private var payday = Calendar.current.date(byAdding: .day, value: 14, to: .now) ?? .now
    @State private var hasPayday = true
    var body: some View {
        PacePage {
            VStack(alignment: .leading, spacing: 17) {
                Text("PACE / 01").font(.caption.bold()).tracking(3).foregroundStyle(PaceStyle.sage)
                Text("Know what you can spend.\nBefore you spend it.")
                    .font(.system(size: 39, weight: .semibold, design: .serif)).tracking(-1.5)
                    .fixedSize(horizontal: false, vertical: true)
                Text("A calmer way to see what is yours to use, what is spoken for, and what comes next.").font(.body).foregroundStyle(.secondary)
                ZStack { Circle().stroke(PaceStyle.sage.opacity(0.5), lineWidth: 1).frame(width: 156, height: 156); Circle().trim(from: 0, to: 0.72).stroke(PaceStyle.lime, style: StrokeStyle(lineWidth: 19, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: 150, height: 150); Text("Make room\nfor living.").font(.system(size: 20, weight: .medium, design: .serif)).multilineTextAlignment(.center) }.frame(maxWidth: .infinity).padding(.vertical, 5)
                if manual {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Currency", selection: $currency) { ForEach(["INR", "USD", "EUR", "GBP", "PLN", "AED"], id: \.self) { Text($0) } }
                        TextField("Opening balance", text: $balance).keyboardType(.decimalPad).accessibilityIdentifier("openingBalance")
                        DatePicker("Opening date", selection: $openingDate, displayedComponents: .date)
                        Toggle("Set next payday", isOn: $hasPayday)
                        if hasPayday { DatePicker("Next payday", selection: $payday, in: Date()..., displayedComponents: .date) }
                        TextField("Savings reserve (optional)", text: $reserve).keyboardType(.decimalPad)
                        Button("Start with my finances") {
                            store.save(AccountProfile(openingBalance: Decimal(string: balance) ?? 0, openingDate: openingDate, currency: currency, nextPayday: hasPayday ? payday : nil, savingsReserve: Decimal(string: reserve) ?? 0))
                        }.buttonStyle(PaceButtonStyle()).accessibilityIdentifier("completeSetup")
                    }.textFieldStyle(.roundedBorder)
                } else {
                    Button("Explore Pace") { store.seedDemo() }.buttonStyle(PaceButtonStyle()).accessibilityIdentifier("exploreSample")
                    Text("Explore with sample transactions stored on this device.").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    Button("Set up my finances") { withAnimation { manual = true } }.font(.headline).frame(maxWidth: .infinity)
                }
            }.padding(.top, 12)
        }
    }
}

struct PaceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(PaceStyle.ink).frame(maxWidth: .infinity).padding(17).background(PaceStyle.lime, in: Capsule()).scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct DashboardView: View {
    @EnvironmentObject private var store: PaceStore
    @State private var showSimulator = false
    @State private var showTransaction = false
    var body: some View {
        NavigationStack {
            PacePage {
                if let profile = store.profile, let result = store.result {
                    VStack(alignment: .leading, spacing: 26) {
                        HStack {
                            VStack(alignment: .leading) { SectionEyebrow(title: Date.now.formatted(.dateTime.weekday(.wide)).uppercased() + " / YOUR MONEY TODAY"); Text("Find your pace.").font(.system(size: 36, weight: .medium, design: .serif)) }
                            Spacer()
                        }.padding(.top, 25)
                        PaceDial(result: result, currency: profile.currency).frame(maxWidth: .infinity).accessibilityIdentifier("paceDial")
                        HStack(alignment: .top, spacing: 20) {
                            VStack(alignment: .leading, spacing: 6) { SectionEyebrow(title: "Balance"); MoneyText(value: result.balance, currency: profile.currency, size: 22) }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 6) { SectionEyebrow(title: "Daily pace"); if let daily = result.daily { MoneyText(value: daily, currency: profile.currency, size: 22) } else { Text("—") } }
                        }.padding(.vertical, 18).overlay(alignment: .top) { Rectangle().fill(PaceStyle.sage.opacity(0.5)).frame(height: 1) }.overlay(alignment: .bottom) { Rectangle().fill(PaceStyle.sage.opacity(0.5)).frame(height: 1) }
                        Button { showTransaction = true } label: { Label("Add transaction", systemImage: "plus") }
                            .buttonStyle(PaceButtonStyle()).accessibilityIdentifier("addTransactionFromDashboard")
                        Button("Plan a purchase  ↗") { showSimulator = true }
                            .font(.subheadline.bold()).frame(maxWidth: .infinity).accessibilityIdentifier("planPurchase")
                        NavigationLink("See the calculation  →") { BreakdownView() }.font(.subheadline.bold()).foregroundStyle(.primary)
                        let totals = store.engine.monthlyTotals(store.transactions, month: .now)
                        HStack { MetricBlock(title: "This month's income", amount: totals.income, currency: profile.currency); MetricBlock(title: "This month's spending", amount: totals.expense, currency: profile.currency) }
                        SectionEyebrow(title: "Coming up")
                        ForEach(result.occurrences.prefix(3)) { due in
                            HStack { Text(due.commitment.title); Spacer(); Text(due.date, format: .dateTime.month(.abbreviated).day()); MoneyText(value: due.commitment.amount, currency: profile.currency, size: 15) }.font(.subheadline)
                        }
                        SectionEyebrow(title: "Recent activity")
                        ForEach(store.transactions.prefix(3)) { TransactionRow(transaction: $0, currency: profile.currency) }
                    }
                }
            }.navigationBarHidden(true).sheet(isPresented: $showSimulator) { PurchaseSimulatorView() }.sheet(isPresented: $showTransaction) { TransactionEditor() }
        }
    }
}

struct MetricBlock: View {
    let title: String; let amount: Decimal; let currency: String
    var body: some View { VStack(alignment: .leading, spacing: 8) { SectionEyebrow(title: title); MoneyText(value: amount, currency: currency, size: 21) }.frame(maxWidth: .infinity, alignment: .leading) }
}

struct BreakdownView: View {
    @EnvironmentObject private var store: PaceStore
    var body: some View {
        PacePage {
            if let result = store.result, let profile = store.profile {
                VStack(alignment: .leading, spacing: 24) {
                    Text("The calculation").font(.system(size: 40, design: .serif)).padding(.top, 30)
                    Text("An estimate from your posted balance, unpaid commitments due through payday, and savings reserve. Expected income is excluded until posted.").foregroundStyle(.secondary)
                    BreakdownLine(title: "Current balance", value: result.balance, currency: profile.currency)
                    BreakdownLine(title: "Upcoming & overdue", value: -result.commitments, currency: profile.currency)
                    BreakdownLine(title: "Savings reserve", value: -result.reserve, currency: profile.currency)
                    Divider()
                    BreakdownLine(title: result.discretionary < 0 ? "Shortfall" : "Safe to spend", value: result.discretionary, currency: profile.currency)
                    if let daily = result.daily { BreakdownLine(title: "Daily pace over \(result.days ?? 0) days", value: daily, currency: profile.currency) }
                    else { Text("Daily pace appears when payday is after today.").font(.footnote).foregroundStyle(.secondary) }
                    SectionEyebrow(title: "Included commitments")
                    ForEach(result.occurrences) { due in BreakdownLine(title: "\(due.commitment.title) · \(due.date.formatted(date: .abbreviated, time: .omitted))", value: due.commitment.amount, currency: profile.currency) }
                }
            }
        }.navigationTitle("Breakdown")
    }
}
struct BreakdownLine: View { let title: String; let value: Decimal; let currency: String; var body: some View { HStack { Text(title); Spacer(); MoneyText(value: value, currency: currency, size: 17) } } }
