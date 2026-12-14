import SwiftUI

struct LocationPermissionView: View {
    var onAllow: () -> Void
    var onSearchInstead: () -> Void

    init(onAllow: @escaping () -> Void, onSearchInstead: @escaping () -> Void) {
        self.onAllow = onAllow
        self.onSearchInstead = onSearchInstead
    }

    private static let sampleDates: (start: Date, peak: Date, end: Date) = {
        let calendar = Calendar.current
        var comps = calendar.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 14
        comps.minute = 15
        let start = calendar.date(from: comps) ?? Date()
        comps.minute = 45
        let peak = calendar.date(from: comps) ?? Date()
        comps.hour = 15
        comps.minute = 30
        let end = calendar.date(from: comps) ?? Date()
        return (start, peak, end)
    }()

    var body: some View {
        let (sampleStart, samplePeak, sampleEnd) = Self.sampleDates
        let startStr = sampleStart.formatted(date: .omitted, time: .shortened)
        let endStr = sampleEnd.formatted(date: .omitted, time: .shortened)
        let peakStr = samplePeak.formatted(date: .omitted, time: .shortened)
        let probStr = (0.8).formatted(.percent)

        return ZStack {
            SkyBackgroundView(scene: .clearDay)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // Introductory block
                    VStack(alignment: .leading, spacing: AppTheme.spacingLarge) {
                        HStack(spacing: AppTheme.cardInnerGap) {
                            Image("AppLogo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 48, height: 48)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .stroke(AppTheme.cardBorder, lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.22), radius: 8, x: 0, y: 4)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("UpThere")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Hyperlocal Forecast")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }

                        Text("See weather where\nyou are")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineSpacing(3)
                            .accessibilityAddTraits(.isHeader)

                        Text("Get hyperlocal conditions and predictive InsightEngine timing for your current location.")
                            .font(.callout)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineSpacing(4)
                    }
                    .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 2)
                    .padding(.top, AppTheme.spacingXXLarge)
                    .padding(.bottom, AppTheme.sectionGap)

                    // InsightEngine value preview card
                    WeatherCard(cornerRadius: AppTheme.radiusCard, padding: AppTheme.spacingCardPadding) {
                        VStack(alignment: .leading, spacing: AppTheme.cardInnerGap) {
                            HStack(spacing: AppTheme.spacingXSmall) {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.accent)
                                Text("Example insight")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer()
                                Text(probStr)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color.white.opacity(0.14)))
                            }

                            HStack(alignment: .center, spacing: AppTheme.cardInnerGap) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(AppTheme.rainBlue.opacity(0.20))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: "cloud.rain.fill")
                                        .font(.title3)
                                        .foregroundStyle(AppTheme.rainBlueLight)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Rain Window · \(startStr) – \(endStr)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Text("Peak precipitation around \(peakStr)")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                        }
                    }
                    .padding(.bottom, AppTheme.spacingXLarge)

                    // Concise benefits
                    WeatherCard(cornerRadius: AppTheme.radiusCard, padding: AppTheme.spacingCardPadding) {
                        VStack(alignment: .leading, spacing: AppTheme.cardInnerGap) {
                            benefitRow(icon: "clock.arrow.circlepath", text: "Minute-by-minute precipitation tracking")
                            benefitRow(icon: "wind", text: "Peak gust & temperature swing forecasts")
                            benefitRow(icon: "lock.shield.fill", text: "Privacy-first: used only to fetch WeatherKit telemetry")
                        }
                    }
                    .padding(.bottom, AppTheme.sectionGap)

                    // Actions
                    VStack(spacing: AppTheme.cardInnerGap) {
                        Button(action: onAllow) {
                            HStack(spacing: AppTheme.spacingSmall) {
                                Image(systemName: "location.fill")
                                    .font(.subheadline.weight(.semibold))
                                Text("Allow location")
                                    .font(.headline)
                            }
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(
                                RoundedRectangle(cornerRadius: 27, style: .continuous)
                                    .fill(Color(red: 0.11, green: 0.44, blue: 0.74))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 27, style: .continuous)
                                            .stroke(Color.white.opacity(0.28), lineWidth: 1)
                                    )
                            )
                        }

                        Button(action: onSearchInstead) {
                            Text("Search for a city instead")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(
                                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                                        .fill(AppTheme.cardGlassTint)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                                .stroke(AppTheme.cardBorder, lineWidth: 0.8)
                                        )
                                )
                        }
                    }
                    .padding(.bottom, AppTheme.spacingXLarge)
                }
                .padding(.horizontal, AppTheme.screenHorizontalMargin)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private func benefitRow(icon: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 22)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }
}

#Preview {
    LocationPermissionView(onAllow: {}, onSearchInstead: {})
}
