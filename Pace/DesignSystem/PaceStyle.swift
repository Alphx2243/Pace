import SwiftUI

enum PaceStyle {
    static let lime = Color(red: 0.83, green: 0.95, blue: 0.41)
    static let coral = Color(red: 0.90, green: 0.55, blue: 0.45)
    static let sage = Color(red: 0.65, green: 0.70, blue: 0.62)
    static let ink = Color(red: 0.09, green: 0.13, blue: 0.11)
    static let ivory = Color(red: 0.96, green: 0.95, blue: 0.91)
    static func background(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.06, green: 0.09, blue: 0.07) : ivory }
    static func foreground(_ scheme: ColorScheme) -> Color { scheme == .dark ? ivory : ink }
    static func surface(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.10, green: 0.14, blue: 0.12) : .white.opacity(0.7) }
}

struct MoneyText: View {
    let value: Decimal
    let currency: String
    var size: CGFloat = 32
    var body: some View {
        Text(value.formatted(.currency(code: currency)))
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .minimumScaleFactor(0.6)
            .lineLimit(1)
    }
}

struct SectionEyebrow: View {
    let title: String
    var body: some View { Text(title.uppercased()).font(.system(size: 11, weight: .bold, design: .rounded)).tracking(2.5).foregroundStyle(.secondary) }
}

struct PaceDial: View {
    let result: SafeToSpend
    let currency: String
    var diameter: CGFloat = 282
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var fraction: Double {
        let total = max(Decimal(1), result.balance)
        return min(1, max(0, NSDecimalNumber(decimal: result.discretionary / total).doubleValue))
    }
    var body: some View {
        ZStack {
            Circle().stroke(PaceStyle.sage.opacity(0.23), lineWidth: 22)
            Circle().trim(from: 0, to: fraction)
                .stroke(result.discretionary < 0 ? PaceStyle.coral : PaceStyle.lime, style: StrokeStyle(lineWidth: 22, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .smooth(duration: 0.55), value: fraction)
            VStack(spacing: 6) {
                SectionEyebrow(title: result.discretionary < 0 ? "Shortfall" : "Safe to spend")
                MoneyText(value: result.discretionary, currency: currency, size: 36)
                Text(result.days.map { "\($0) days until payday" } ?? "Set a payday for a daily pace")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(35)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Safe to spend \(result.discretionary.formatted(.currency(code: currency))). \(result.days.map { "\($0) days until payday" } ?? "Payday not set")")
    }
}
