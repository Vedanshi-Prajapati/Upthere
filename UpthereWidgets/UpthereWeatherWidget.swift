import WidgetKit
import SwiftUI

import CoreLocation

// MARK: - Models

typealias WidgetHourlyItem = WidgetHourlySnapshot
typealias WidgetDailyItem = WidgetDailySnapshot

// MARK: - Main Widget

struct UpthereWeatherWidget: Widget {
    let kind: String = "UpthereWeatherWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WeatherWidgetTimelineProvider()) { entry in
            UpthereWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetSkyBackground()
                }
        }
        .configurationDisplayName("UpThere Weather")
        .description("Current weather, hourly timeline, and precipitation insights.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

// MARK: - Background View

struct WidgetSkyBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.12, green: 0.35, blue: 0.75),
                Color(red: 0.04, green: 0.15, blue: 0.42)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Widget Entry View

struct UpthereWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: WeatherWidgetEntry

    func displayTemp(_ celsius: Int) -> Int {
        if AppGroup.defaults.string(forKey: "settings.temperatureUnit") == "Fahrenheit (°F)" {
            return Int(round(Double(celsius) * 9.0 / 5.0 + 32.0))
        }
        return celsius
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            circularAccessoryView
        case .accessoryRectangular:
            rectangularAccessoryView
        case .accessoryInline:
            inlineAccessoryView
        case .systemSmall:
            smallWidgetView
        case .systemMedium:
            mediumWidgetView
        case .systemLarge:
            largeWidgetView
        default:
            smallWidgetView
        }
    }

    // MARK: - Lock Screen Accessories

    private var circularAccessoryView: some View {
        Group {
            if entry.isEmpty {
                VStack(spacing: 2) {
                    Image(systemName: "cloud.fill")
                        .font(.caption)
                    Text("Open")
                        .font(.caption2.bold())
                }
            } else {
                let temp = displayTemp(entry.temperature)
                let lowerBound = Double(min(displayTemp(entry.low), temp))
                let upperBound = Double(max(displayTemp(entry.high), temp + 1))
                Gauge(value: Double(temp), in: lowerBound...upperBound) {
                    Image(systemName: entry.symbolName)
                } currentValueLabel: {
                    Text("\(temp)°")
                        .font(.headline)
                }
                .gaugeStyle(.accessoryCircular)
            }
        }
    }

    private var rectangularAccessoryView: some View {
        Group {
            if entry.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "cloud.fill")
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("UpThere")
                            .font(.headline)
                        Text("Open UpThere to set your location")
                            .font(.caption2)
                            .lineLimit(2)
                    }
                }
            } else if entry.isStale {
                HStack(spacing: 8) {
                    Image(systemName: entry.symbolName)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(entry.cityName) · \(displayTemp(entry.temperature))°")
                            .font(.subheadline.bold())
                        Text("Open UpThere to load weather")
                            .font(.caption2)
                            .lineLimit(1)
                        if let updated = entry.updatedAtText {
                            Text(updated)
                                .font(.caption2)
                        }
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: entry.symbolName)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(entry.cityName) · \(displayTemp(entry.temperature))°")
                            .font(.subheadline.bold())
                        Text(entry.condition)
                            .font(.caption2)
                        if entry.rainChance > 0 {
                            Text("Rain: \(entry.rainChance)%")
                                .font(.caption2.weight(.semibold))
                        }
                    }
                }
            }
        }
    }

    private var inlineAccessoryView: some View {
        if entry.isEmpty {
            return Text("Open UpThere to set your location")
        } else if entry.isStale {
            let updateSuffix = entry.updatedAtText.map { " · \($0)" } ?? ""
            return Text("\(entry.cityName): Open UpThere\(updateSuffix)")
        } else {
            return Text("\(entry.cityName): \(displayTemp(entry.temperature))° · \(entry.condition)")
        }
    }

    // MARK: - System Small

    private var smallWidgetView: some View {
        Group {
            if entry.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "cloud.sun.fill")
                        .font(.title2)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("UpThere")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Open UpThere to set your location")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(4)
            } else if entry.isStale {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(entry.cityName)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: entry.symbolName)
                            .symbolRenderingMode(.multicolor)
                            .font(.title3)
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    Spacer()

                    Text("\(displayTemp(entry.temperature))°")
                        .font(.system(.largeTitle, design: .rounded).weight(.light))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text("Open UpThere to load weather")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)

                    if let updated = entry.updatedAtText {
                        Text(updated)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.rainBlueLight)
                    }
                }
                .padding(4)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(entry.cityName)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: entry.symbolName)
                            .symbolRenderingMode(.multicolor)
                            .font(.title3)
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    Spacer()

                    Text("\(displayTemp(entry.temperature))°")
                        .font(.system(.largeTitle, design: .rounded).weight(.light))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text(entry.condition)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)

                    HStack {
                        Text("H \(displayTemp(entry.high))°  L \(displayTemp(entry.low))°")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textTertiary)

                        Spacer()

                        if entry.rainChance > 0 {
                            HStack(spacing: 2) {
                                Image(systemName: "umbrella.fill")
                                    .font(.caption2)
                                Text("\(entry.rainChance)%")
                                    .font(.caption2.weight(.semibold))
                            }
                            .foregroundStyle(AppTheme.rainBlueLight)
                        }
                    }

                    // Apple Weather Attribution
                    HStack(spacing: 3) {
                        Spacer()
                        Image(systemName: "apple.logo")
                            .font(.system(size: 8))
                        Text("Weather")
                            .font(.system(size: 8, weight: .medium))
                    }
                    .foregroundStyle(AppTheme.textTertiary)
                }
                .padding(4)
            }
        }
    }

}
