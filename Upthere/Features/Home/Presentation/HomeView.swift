import SwiftUI

// MARK: - HomeView

struct HomeView: View {
    private let viewModel: HomeViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isHomeTabSelected) private var isHomeTabSelected
    @Environment(\.hasSharedSkyBackground) private var hasSharedSkyBackground
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.weatherFormatter) private var weatherFormatter
    @State private var hasAppeared = false
    var onNavigateToInsights: (() -> Void)?

    init(viewModel: HomeViewModel, onNavigateToInsights: (() -> Void)? = nil) {
        self.viewModel = viewModel
        self.onNavigateToInsights = onNavigateToInsights
    }

    private var animationManager = WeatherAnimationManager.shared

    private var isAnimationPaused: Bool {
        animationManager.shouldPause(
            scenePhase: scenePhase,
            isHomeTab: isHomeTabSelected,
            reduceMotion: reduceMotion
        )
    }

    var body: some View {
        homeContent
            .environment(\.isWeatherAnimationPaused, isAnimationPaused)
            .task {
                if !hasAppeared {
                    hasAppeared = true
                    await viewModel.loadWeather()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    handleAppBecameActive()
                }
            }
    }

    private var homeContent: some View {
        ZStack {
            if !hasSharedSkyBackground {
                WeatherBackgroundView(
                    condition: viewModel.displayedWeather?.condition,
                    symbolName: viewModel.displayedWeather?.weatherSymbolName,
                    isPaused: isAnimationPaused
                )
            }

            if let weather = viewModel.displayedWeather {
                WeatherScrollContent(
                    weather: weather,
                    insights: viewModel.homeInsights(for: weather, now: Date(), unit: weatherFormatter.preferences.temperatureUnit),
                    banner: bannerForState,
                    isCurrentLocation: viewModel.isCurrentLocation,
                    isAnimationPaused: isAnimationPaused,
                    onNavigateToInsights: onNavigateToInsights,
                    onRetry: {
                        Task {
                            await viewModel.retryLocation()
                        }
                    },
                    onOpenSettings: {
                        viewModel.openSettings()
                    }
                )
                .refreshable {
                    await viewModel.refreshWeather()
                }
            } else {
                switch viewModel.state {
                case .idle, .loading:
                    LoadingSkeletonView()
                case .error:
                    NetworkErrorView {
                        Task { await viewModel.loadWeather(force: true) }
                    }
                case .loaded:
                    LoadingSkeletonView()
                }
            }
        }
    }

    private var bannerForState: HomeViewModel.BannerType? {
        if case .loaded(_, let banner) = viewModel.state {
            return banner
        }
        return nil
    }

    private func handleAppBecameActive() {
        viewModel.invalidateInsights()
        guard let weather = viewModel.displayedWeather else {
            Task { await viewModel.loadWeather() }
            return
        }
        let age = Date().timeIntervalSince(weather.fetchTimestamp)
        if age > 600 {
            Task { await viewModel.refreshWeather() }
        } else {
            Task {
                await RainActivityManager.shared.updateOnForegroundRefresh(
                    hourly: weather.hourlyForecast,
                    city: weather.cityName
                )
            }
        }
    }
}

// MARK: - WeatherScrollContent

struct WeatherScrollContent: View {
    let weather: Weather
    var insights: HomeViewModel.HomeInsights?
    let banner: HomeViewModel.BannerType?
    let isCurrentLocation: Bool
    var isAnimationPaused: Bool = false
    var onNavigateToInsights: (() -> Void)?
    var onRetry: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    var effectiveInsights: HomeViewModel.HomeInsights {
        insights ?? HomeViewModel.HomeInsights(weather: weather, now: Date(), unit: weatherFormatter.preferences.temperatureUnit)
    }

    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.weatherFormatter) var weatherFormatter

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if let banner = banner {
                    bannerView(banner)
                }

                headerSection
                    .accessibilitySortPriority(10)
                temperatureSection
                    .accessibilitySortPriority(9)
                descriptionSection
                    .accessibilitySortPriority(8)
                if let alert = weather.alert, !alert.isExpired {
                    alertSection(alert)
                        .accessibilitySortPriority(7.5)
                }
                divider
                insightSection
                    .accessibilitySortPriority(7)
                temperatureChart
                    .accessibilitySortPriority(6)
                precipitationChart
                    .accessibilitySortPriority(5)
                metricsGrid
                    .accessibilitySortPriority(4)
                divider
                todaySection
                    .accessibilitySortPriority(3)
                AttributionView()
                    .padding(.top, AppTheme.spacingLarge)
                    .accessibilitySortPriority(2)
            }
            .padding(.horizontal, AppTheme.spacingXLarge)
            .padding(.top, AppTheme.spacingSmall)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .contentMargins(.bottom, AppTheme.tabBarClearance, for: .scrollContent)
    }

    // MARK: Banner
    @ViewBuilder
    private func bannerView(_ banner: HomeViewModel.BannerType) -> some View {
        let content = HStack(spacing: AppTheme.spacingSmall) {
            switch banner {
            case .cached(let time):
                Image(systemName: "clock.arrow.circlepath")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Text("Showing cached forecast from \(time)")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            case .offline(let time):
                Image(systemName: "wifi.slash")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Text("Offline · Saved forecast from \(time)")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            case .refreshFailed(let reason):
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.alertAmber)
                Text("Could not refresh: \(reason)")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppTheme.textPrimary)
            case .locationFallback(let message, _):
                Image(systemName: "location.slash.fill")
                    .font(AppFont.footnoteSemibold)
                    .foregroundStyle(AppTheme.accent)
                Text(message)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppTheme.textPrimary)
            }
            Spacer()
        }
        .foregroundStyle(AppTheme.textSecondary)
        .padding(.horizontal, 14)
        .padding(.vertical, AppTheme.spacingSmall)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.radiusSmall, style: .continuous)
                .fill(Color.white.opacity(0.12))
        )

        if case .locationFallback(_, let action) = banner, action != nil {
            Button {
                handleBannerTap(banner)
            } label: {
                content
            }
            .buttonStyle(.plain)
            .padding(.bottom, AppTheme.spacingMedium)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("home_banner_action")
            .accessibilitySortPriority(11)
        } else {
            content
                .padding(.bottom, AppTheme.spacingMedium)
                .accessibilityElement(children: .combine)
                .accessibilitySortPriority(11)
        }
    }

    private func handleBannerTap(_ banner: HomeViewModel.BannerType) {
        guard case .locationFallback(_, let action) = banner else { return }
        switch action {
        case .openSettings:
            if let onOpenSettings {
                onOpenSettings()
            } else if let url = URL(string: UIApplication.openSettingsURLString),
                      UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            }
        case .retry:
            onRetry?()
        case nil:
            break
        }
    }

    // MARK: Header
    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    if isCurrentLocation {
                        Image(systemName: "location.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    Text(weather.cityName)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(weather.locationSubtitle)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
        }
        .padding(.top, AppTheme.spacingSmall)
        .padding(.bottom, AppTheme.spacingMedium)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(weather.cityName), \(weather.locationSubtitle)")
    }

    // MARK: Hero Weather Display (Temperature & Prominent Illustration Graphic)
    private var temperatureSection: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: AppTheme.spacingMedium) {
                    heroTextContent
                    heroIllustration
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    heroTextContent
                    Spacer(minLength: 8)
                    heroIllustration
                }
            }
        }
        .padding(.bottom, AppTheme.spacingLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(weather.condition), \(weatherFormatter.tempWithUnit(weather.temperature)), " +
            "Feels like \(weatherFormatter.temp(weather.feelsLike)), " +
            "High \(weatherFormatter.temp(weather.highTemperature)), " +
            "Low \(weatherFormatter.temp(weather.lowTemperature))"
        )
        .accessibilityIdentifier("hero_section")
    }

    @Environment(\.accessibilityDifferentiateWithoutColor) var differentiateWithoutColor

    private var heroTextContent: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingXXSmall) {
            ScaledHeroTemperature(weather.temperature)
                .accessibilityIdentifier("hero_temperature")

            Text(weather.condition)
                .font(AppFont.title2Bold)
                .foregroundStyle(AppTheme.textPrimary)

            let feelsLike = weatherFormatter.temp(weather.feelsLike)
            let high = weatherFormatter.temp(weather.highTemperature)
            let low = weatherFormatter.temp(weather.lowTemperature)
            Text("Feels like \(feelsLike) · Today H/L \(high) \(low)")
                .font(AppFont.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .accessibilityIdentifier("hero_text_content")
        // Soft shadow for legibility — no rectangular box, no opaque fill
        .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 2)
    }

    private var heroIllustration: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isAnimationPaused)) { timeline in
            let t = isAnimationPaused ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            WeatherIllustrationView(
                condition: weather.condition,
                symbolName: weather.weatherSymbolName,
                size: 76,
                animated: true
            )
            .environment(\.weatherClockTime, t)
        }
    }

    // MARK: Description
    private var descriptionSection: some View {
        Text(weather.description)
            .font(.subheadline)
            .foregroundStyle(AppTheme.textSecondary)
            .lineSpacing(4)
            .padding(.bottom, AppTheme.spacingXLarge)
    }

    // MARK: Divider
    private var divider: some View {
        Rectangle()
            .fill(AppTheme.separator)
            .frame(height: 1)
            .padding(.bottom, AppTheme.spacingXLarge)
    }
}

// MARK: - Preview

#if DEBUG
private func makePreviewHomeViewModel() -> HomeViewModel {
    let repo = MockWeatherRepository()
    let uc = GetWeatherUseCase(repository: repo)
    let suite = UserDefaults(suiteName: "com.vedanshi.upthereapp.preview") ?? .standard
    return HomeViewModel(getWeatherUseCase: uc, defaults: suite)
}

#Preview("Home") {
    ZStack {
        AppTheme.backgroundGradient.ignoresSafeArea()
        HomeView(viewModel: makePreviewHomeViewModel())
    }
}

#Preview("Home AX3") {
    ZStack {
        AppTheme.backgroundGradient.ignoresSafeArea()
        HomeView(viewModel: makePreviewHomeViewModel())
    }
    .dynamicTypeSize(.accessibility3)
}
#endif
