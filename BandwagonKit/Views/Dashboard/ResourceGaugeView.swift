import SwiftUI

public struct ResourceGaugeCardView: View {
    public let titleKey: LocalizedStringKey
    public let icon: String
    public let percentage: Double
    public let detailText: String
    public let subDetailText: String?
    public let accentColor: Color

    private var barColor: Color {
        if percentage >= 0.90 {
            return .red
        } else if percentage >= 0.75 {
            return .orange
        }
        return accentColor
    }

    private var valueColor: Color {
        if percentage >= 0.90 {
            return .red
        } else if percentage >= 0.75 {
            return .orange
        }
        return .primary
    }

    public init(
        titleKey: LocalizedStringKey,
        icon: String,
        percentage: Double,
        detailText: String,
        subDetailText: String? = nil,
        accentColor: Color = .accentColor
    ) {
        self.titleKey = titleKey
        self.icon = icon
        self.percentage = min(max(percentage, 0.0), 1.0)
        self.detailText = detailText
        self.subDetailText = subDetailText
        self.accentColor = accentColor
    }

    public var body: some View {
        MetricTile {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Label {
                        Text(titleKey)
                    } icon: {
                        Image(systemName: icon)
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                    Spacer()

                    Text(String(format: "%.1f%%", percentage * 100))
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(valueColor)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.secondary.opacity(0.14))
                            .frame(height: 6)

                        if percentage > 0 {
                            Capsule()
                                .fill(barColor)
                                .frame(width: max(geo.size.width * percentage, 3), height: 6)
                                .animation(.spring(response: 0.4, dampingFraction: 1.0), value: percentage)
                        }
                    }
                }
                .frame(height: 6)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(detailText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)

                    Spacer()

                    if let subDetail = subDetailText, !subDetail.isEmpty {
                        Text(subDetail)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}
