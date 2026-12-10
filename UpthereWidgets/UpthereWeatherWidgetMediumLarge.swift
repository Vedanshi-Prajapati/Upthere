import WidgetKit
import SwiftUI

extension UpthereWidgetEntryView {

    // MARK: - System Medium

    var mediumWidgetView: some View {
        Group {
            if entry.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "cloud.sun.fill")
                        .font(.title)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("UpThere Weather")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Open UpThere to set your location")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(4)
            } else {
                HStack(spacing: 16) {
                    // Left pane: Current weather
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(entry.cityName)
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                            Image(systemName: "location.fill")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textTertiary)
                        }

                        Text("\(displayTemp(entry.temperature))°")
                            .font(.system(.largeTitle, design: .rounded).weight(.light))
                            .foregroundStyle(AppTheme.textPrimary)

                        Text(entry.isStale ? "Open UpThere to load weather" : entry.condition)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)

                        if let updated = entry.updatedAtText {
                            Text(updated)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.rainBlueLight)
                        } else {
                            Text("H \(displayTemp(entry.high))°  L \(displayTemp(entry.low))°")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Divider()
                        .overlay(Color.white.opacity(0.24))

                    // Right pane: 4-hour timeline strip
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            ForEach(entry.hourly.prefix(4)) { item in
                                VStack(spacing: 5) {
                                    Text(item.time)
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(AppTheme.textTertiary)

                                    Image(systemName: item.symbol)
                                        .symbolRenderingMode(.multicolor)
                                        .font(.subheadline)
                                        .foregroundStyle(AppTheme.textPrimary)

                                    Text("\(displayTemp(item.temp))°")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)

                                    if item.rainProb > 0 {
                                        Text("\(item.rainProb)%")
                                            .font(.caption2.bold())
                                            .foregroundStyle(AppTheme.rainBlueLight)
                                    } else {
                                        Text(" ")
                                            .font(.caption2)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }

                        // Apple Weather Attribution
                        HStack {
                            Spacer()
                            if let legalURL = URL(string: "https://weatherkit.apple.com/legal-attribution.html") {
                                Link(destination: legalURL) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "apple.logo")
                                            .font(.caption2)
                                        Text("Weather")
                                            .font(.caption2.weight(.medium))
                                    }
                                    .foregroundStyle(AppTheme.textTertiary)
                                }
                            } else {
                                // Documented fallback: render non-interactive attribution text if URL fails to parse
                                HStack(spacing: 3) {
                                    Image(systemName: "apple.logo")
                                        .font(.caption2)
                                    Text("Weather")
                                        .font(.caption2.weight(.medium))
                                }
                                .foregroundStyle(AppTheme.textTertiary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(4)
            }
        }
    }

    // MARK: - System Large

    var largeWidgetView: some View {
        Group {
            if entry.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "cloud.sun.fill")
                        .font(.largeTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("UpThere Weather")
                        .font(.title2.bold())
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Open UpThere to set your location")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(4)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.cityName)
                                .font(.title3.bold())
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(entry.isStale
                                 ? "Open UpThere to load weather"
                                 : "\(entry.condition) · Feels like \(displayTemp(entry.feelsLike))°")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Text("\(displayTemp(entry.temperature))°")
                            .font(.system(.largeTitle, design: .rounded).weight(.light))
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    // Insight pill
                    HStack(spacing: 6) {
                        Image(systemName: entry.isStale ? "clock.arrow.circlepath" : "umbrella.fill")
                            .font(.caption2)
                        Text(entry.rainInsight)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(AppTheme.rainBlueLight)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                    )

                    // Hourly timeline
                    HStack(spacing: 8) {
                        ForEach(entry.hourly.prefix(5)) { item in
                            VStack(spacing: 4) {
                                Text(item.time)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(AppTheme.textTertiary)

                                Image(systemName: item.symbol)
                                    .symbolRenderingMode(.multicolor)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)

                                Text("\(displayTemp(item.temp))°")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                if item.rainProb > 0 {
                                    Text("\(item.rainProb)%")
                                        .font(.caption2.bold())
                                        .foregroundStyle(AppTheme.rainBlueLight)
                                } else {
                                    Text(" ")
                                        .font(.caption2)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )

                    // 3-day forecast preview
                    VStack(spacing: 6) {
                        ForEach(entry.daily.prefix(3)) { item in
                            HStack {
                                Text(item.day)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(width: 45, alignment: .leading)

                                Image(systemName: item.symbol)
                                    .symbolRenderingMode(.multicolor)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(width: 25)

                                if item.rainProb > 0 {
                                    Text("\(item.rainProb)%")
                                        .font(.caption2.bold())
                                        .foregroundStyle(AppTheme.rainBlueLight)
                                        .frame(width: 32, alignment: .leading)
                                } else {
                                    Spacer()
                                        .frame(width: 32)
                                }

                                Spacer()

                                Text("L \(displayTemp(item.low))°   H \(displayTemp(item.high))°")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )

                    // Apple Weather Attribution
                    HStack {
                        Spacer()
                        if let legalURL = URL(string: "https://weatherkit.apple.com/legal-attribution.html") {
                            Link(destination: legalURL) {
                                HStack(spacing: 4) {
                                    Image(systemName: "apple.logo")
                                        .font(.caption2)
                                    Text("Weather")
                                        .font(.caption2.weight(.medium))
                                    Text("• Data Sources")
                                        .font(.caption2)
                                }
                                .foregroundStyle(AppTheme.textTertiary)
                            }
                        } else {
                            // Documented fallback: render non-interactive attribution text if URL fails to parse
                            HStack(spacing: 4) {
                                Image(systemName: "apple.logo")
                                    .font(.caption2)
                                Text("Weather")
                                    .font(.caption2.weight(.medium))
                                Text("• Data Sources")
                                    .font(.caption2)
                            }
                            .foregroundStyle(AppTheme.textTertiary)
                        }
                    }
                }
                .padding(4)
            }
        }
    }
}

