import SwiftUI

struct LocationRowView: View {
    let location: SavedLocation
    let isSelected: Bool
    let weatherSummary: (temperature: Double, symbolName: String)?
    var onSelect: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.weatherFormatter) private var weatherFormatter

    var body: some View {
        Button(action: { onSelect?() }) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    accessibilityContent
                } else {
                    regularContent
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Color.white.opacity(0.12) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("location_row_\(location.cityName)")
        .accessibilityLabel("\(location.cityName), \(subtitleText)\(isSelected ? ", Selected" : "")")
    }

    private var accessibilityContent: some View {
        VStack(alignment: .leading, spacing: 6) {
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
                    Image(systemName: "checkmark")
                        .font(AppFont.bodySemibold)
                        .foregroundStyle(AppTheme.accent)
                }
            }

            Text(subtitleText)
                .font(AppFont.footnote)
                .foregroundStyle(AppTheme.textSecondary)

            if let summary = weatherSummary {
                HStack(spacing: 8) {
                    Text(weatherFormatter.temp(summary.temperature))
                        .font(AppFont.headline)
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
        HStack(spacing: 12) {
            if location.isCurrentLocation {
                Image(systemName: "location.fill")
                    .font(AppFont.subheadlineSemibold)
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 18)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(location.cityName)
                    .font(AppFont.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(subtitleText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let summary = weatherSummary {
                HStack(spacing: 8) {
                    Text(weatherFormatter.temp(summary.temperature))
                        .font(AppFont.headline)
                        .foregroundStyle(AppTheme.textPrimary)

                    Image(systemName: summary.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .symbolVariant(.fill)
                        .foregroundStyle(AppTheme.textPrimary)
                        .font(AppFont.title2)
                        .frame(width: 26, height: 26)
                }
            }

            if isSelected {
                Image(systemName: "checkmark")
                    .font(AppFont.bodySemibold)
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 20)
            }
        }
    }

    private var subtitleText: String {
        if location.isCurrentLocation {
            return location.regionName.isEmpty ? "Default location" : location.regionName
        } else {
            return location.regionName
        }
    }
}

