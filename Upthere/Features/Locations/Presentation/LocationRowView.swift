import SwiftUI

struct LocationRowView: View {
    let location: SavedLocation
    let isSelected: Bool
    var isHome: Bool = false
    let weatherSummary: (temperature: Double, symbolName: String)?
    var onSelect: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.weatherFormatter) private var weatherFormatter

    var body: some View {
        Button(action: { onSelect?() }) {
            WeatherCard(
                cornerRadius: AppTheme.radiusCard,
                padding: EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16),
                borderColor: isSelected ? AppTheme.accent.opacity(0.9) : AppTheme.cardBorder
            ) {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        accessibilityContent
                    } else {
                        regularContent
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.radiusCard, style: .continuous)
                    .fill(isSelected ? AppTheme.accent.opacity(0.12) : Color.clear)
                    .allowsHitTesting(false)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("location_row_\(location.cityName)")
        .accessibilityLabel("\(location.cityName), \(subtitleText)\(isSelected ? ", Selected" : "")")
    }

    private var accessibilityContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if location.isCurrentLocation {
                    Image(systemName: "location.fill")
                        .font(AppFont.subheadlineSemibold)
                        .foregroundStyle(AppTheme.accent)
                }
                Text(location.cityName)
                    .font(AppFont.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(AppFont.bodySemibold)
                        .foregroundStyle(AppTheme.accent)
                }
            }

            HStack(spacing: 6) {
                if location.isCurrentLocation {
                    currentBadge
                } else if isHome {
                    homeBadge
                }
                Text(subtitleText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if let summary = weatherSummary {
                HStack(spacing: 8) {
                    Text(weatherFormatter.temp(summary.temperature))
                        .font(AppFont.headline)
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)

                    Image(systemName: summary.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .symbolVariant(.fill)
                        .foregroundStyle(AppTheme.textPrimary)
                        .font(AppFont.title2)
                }
            }
        }
    }

    private var regularContent: some View {
        HStack(spacing: AppTheme.cardInnerGap) {
            if location.isCurrentLocation {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(AppTheme.accent.opacity(0.22))
                        .frame(width: 32, height: 32)
                    Image(systemName: "location.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(location.cityName)
                        .font(AppFont.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    if location.isCurrentLocation {
                        currentBadge
                    } else if isHome {
                        homeBadge
                    }
                }
                Text(subtitleText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                if let summary = weatherSummary {
                    Text(weatherFormatter.temp(summary.temperature))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)

                    Image(systemName: summary.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .symbolVariant(.fill)
                        .foregroundStyle(AppTheme.textPrimary)
                        .font(.title3)
                        .frame(width: 26, height: 26)
                } else {
                    Text("--")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }
        }
    }

    private var currentBadge: some View {
        Text(location.regionName.localizedCaseInsensitiveContains("GPS") ? "GPS" : "Default")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(AppTheme.accent.opacity(0.18)))
    }

    private var homeBadge: some View {
        Text("Home")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.alertAmber)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(AppTheme.alertAmber.opacity(0.18)))
    }

    private var subtitleText: String {
        if location.isCurrentLocation {
            return location.regionName.isEmpty ? "Default location" : location.regionName
        } else {
            return location.regionName
        }
    }
}

