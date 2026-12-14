import SwiftUI

// MARK: - MetricCell

struct MetricCell: View {
    let title: String
    let value: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingXXSmall) {
            Text(LocalizedStringKey(title))
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(LocalizedStringKey(subtitle))
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .padding(.horizontal, AppTheme.spacingLarge)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - TodayCell

struct TodayCell: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingXXSmall) {
            Text(LocalizedStringKey(label))
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .padding(.horizontal, AppTheme.spacingLarge)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - PrecipitationBarChart

struct PrecipitationBarChart: View {
    let hourly: [HourlyWeather]

    private var summary: String {
        let maxPrecip = Int(round((hourly.map(\.precipitationProbability).max() ?? 0) * 100))
        let peakHour = hourly.max(by: { $0.precipitationProbability < $1.precipitationProbability })
        if maxPrecip >= 10, let peakHour = peakHour {
            return "Peak chance of \(maxPrecip)% around \(peakHour.time)"
        } else {
            return "No precipitation expected in the next \(hourly.count) hours"
        }
    }

    var body: some View {
        VStack(spacing: AppTheme.spacingSmall) {
            GeometryReader { geo in
                let count = max(1, hourly.count)
                let barWidth: CGFloat = max(2, (geo.size.width - CGFloat(count - 1) * 3) / CGFloat(count))
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(hourly) { item in
                        let isHighlight = item.precipitationProbability >= 0.50
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(isHighlight ? AppTheme.rainBlueLight : AppTheme.rainBlue.opacity(0.45))
                            .frame(
                                width: barWidth,
                                height: max(4, geo.size.height * item.precipitationProbability)
                            )
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }

            // Dynamic time labels for key slots
            if let first = hourly.first, let last = hourly.last {
                HStack {
                    Text(first.time)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if hourly.count > 4 {
                        Text(hourly[hourly.count / 3].time)
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                        Text(hourly[2 * hourly.count / 3].time)
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    Text(last.time)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Precipitation probability chart")
        .accessibilityValue(summary)
    }
}

