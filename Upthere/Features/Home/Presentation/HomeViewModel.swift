import Foundation
import CoreLocation
import Observation
import os

@Observable
@MainActor
final class HomeViewModel {
    private let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "HomeViewModel")
    enum BannerType: Equatable {
        case cached(lastUpdated: String)
        case offline(lastUpdated: String)
        case refreshFailed(reason: String)
        case locationFallback(message: String, action: LocationBannerAction? = nil)
    }

    enum ViewState: Equatable {
        case idle
        case loading(isSilent: Bool)
        case loaded(weather: Weather, banner: BannerType?)
        case error(message: String, isRetryable: Bool)
    }

    private(set) var state: ViewState = .idle
    private(set) var selectedLocation: SavedLocation?
    private(set) var isRefreshing: Bool = false
    private(set) var currentLoadedWeather: Weather?
    @ObservationIgnored private(set) var currentInsights: HomeInsights?
    private(set) var activeTask: Task<Void, Never>?
    var isCurrentLocation: Bool {
        selectedLocation == nil || selectedLocation?.isCurrentLocation == true
    }

    let locationService: LocationService
    let weatherUseCase: any GetWeatherUseCaseProtocol
    private var getWeatherUseCase: any GetWeatherUseCaseProtocol { weatherUseCase }
    private let cacheManager: WeatherCacheManager
    let locationsManager: SavedLocationsManager
    private let refreshCoordinator: (any WeatherRefreshCoordinating)?
    private let defaults: UserDefaults
    private let openSettingsAction: (() -> Void)?
    private var locationTask: Task<Void, Never>?
    private var latestRequestId = UUID()

    init(
        getWeatherUseCase: any GetWeatherUseCaseProtocol,
        refreshCoordinator: (any WeatherRefreshCoordinating)? = nil,
        cacheManager: WeatherCacheManager? = nil,
        locationsManager: SavedLocationsManager? = nil,
        locationService: LocationService? = nil,
        notificationScheduler: (any NotificationScheduling)? = nil,
        defaults: UserDefaults = AppGroup.defaults,
        openSettingsAction: (() -> Void)? = nil
    ) {
        self.weatherUseCase = getWeatherUseCase
        self.cacheManager = cacheManager ?? WeatherCacheManager(defaults: defaults)
        let locManager = locationsManager ?? SavedLocationsManager(defaults: defaults)
        self.locationsManager = locManager
        self.selectedLocation = locManager.selectedLocation
        let locService = locationService ?? LocationService()
        self.locationService = locService
        self.defaults = defaults
        self.openSettingsAction = openSettingsAction

        if let refreshCoordinator {
            self.refreshCoordinator = refreshCoordinator
        } else if let notificationScheduler {
            self.refreshCoordinator = WeatherRefreshCoordinator(
                widgetSnapshotWriter: NoOpWidgetSnapshotWriter(),
                spotlightIndexer: NoOpSpotlightIndexer(),
                rainActivityUpdater: NoOpRainActivityUpdater(),
                notificationScheduler: notificationScheduler,
                fetchMetrics: NoOpFetchMetrics(),
                defaults: defaults
            )
        } else {
            self.refreshCoordinator = nil
        }

        // Consume AsyncStream of location updates
        self.locationTask = Task { [weak self, locService] in
            for await _ in locService.locationUpdates {
                guard let self = self else { break }
                if self.selectedLocation == nil {
                    if self.activeTask != nil || self.isRefreshing {
                        continue
                    }
                    await self.loadWeather(force: true)
                }
            }
        }

        locService.onCityResolved = { [weak self] newCity in
            self?.updateDisplayedCityName(newCity)
        }
    }

    var displayedWeather: Weather? {
        if let current = currentLoadedWeather {
            return current
        }
        switch state {
        case .loaded(let weather, _):
            return weather
        case .loading, .idle, .error:
            return nil
        }
    }

    // MARK: - Home Insights Value Type
    struct HomeInsights: Equatable, Sendable {
        struct RainWindowInsight: Equatable, Sendable {
            let title: String
            let timeRange: String
            let detail: String
            let isRainWithinTwoHours: Bool
        }

        let rainInsight: RainWindowInsight?
        let warmingSummary: String
        let hasPrecipitationInNext24Hours: Bool
        let computedAt: Date
        let unit: TemperatureUnit
        let weather: Weather

        init(weather: Weather, now: Date = Date(), unit: TemperatureUnit = .celsius) {
            self.weather = weather
            self.computedAt = now
            self.unit = unit
            let hourly = weather.hourlyForecast
            if let rain = InsightEngine().rainWindow(from: hourly) {
                let startStr = rain.startDate.formatted(.dateTime.hour())
                let endStr = rain.endDate.formatted(.dateTime.hour())
                let timeRange = startStr == endStr ? String(localized: "Around \(startStr)") : "\(startStr) – \(endStr)"

                let peakStr = rain.peakDate.formatted(.dateTime.hour())
                let peakPercent = Int((rain.peakProbability * 100).rounded())
                let detail = String(localized: "Peak precipitation around \(peakStr), \(peakPercent)% probability.")

                let title: String
                if rain.peakProbability >= 0.70 {
                    title = String(localized: "Heavy rain expected")
                } else if rain.peakProbability >= 0.50 {
                    title = String(localized: "Rain expected")
                } else {
                    title = String(localized: "Showers likely")
                }

                let isNear = RainActivityStateCalculator.isRainWithinTwoHours(rainWindow: rain, now: now)
                self.rainInsight = RainWindowInsight(
                    title: title,
                    timeRange: timeRange,
                    detail: detail,
                    isRainWithinTwoHours: isNear
                )
            } else {
                self.rainInsight = nil
            }

            let maxPrecip = hourly.prefix(24).map(\.precipitationProbability).max() ?? 0
            self.hasPrecipitationInNext24Hours = maxPrecip >= 0.05

            if let minHour = hourly.min(by: { $0.temperature < $1.temperature }),
               let maxHour = hourly.max(by: { $0.temperature < $1.temperature }),
               hourly.count >= 2 {
                let earlier = minHour.date <= maxHour.date ? minHour : maxHour
                let later = minHour.date <= maxHour.date ? maxHour : minHour
                let earlierTemp = unit.convert(earlier.temperature)
                let laterTemp = unit.convert(later.temperature)
                let diff = Int(round(laterTemp - earlierTemp))
                if abs(diff) >= 1 {
                    let startH = earlier.date.formatted(.dateTime.hour())
                    let endH = later.date.formatted(.dateTime.hour())
                    let sign = diff > 0 ? "+" : ""
                    let changeVal = "\(sign)\(diff)°"
                    self.warmingSummary = String(localized: "\(changeVal) change from \(startH) to \(endH)")
                } else {
                    self.warmingSummary = weather.warmingInsight
                }
            } else {
                self.warmingSummary = weather.warmingInsight
            }
        }
    }

    func homeInsights(for weather: Weather, now: Date = Date(), unit: TemperatureUnit = .celsius) -> HomeInsights {
        if let current = currentInsights,
           current.weather == weather,
           current.unit == unit,
           abs(now.timeIntervalSince(current.computedAt)) < 300 {
            return current
        }
        let computed = HomeInsights(weather: weather, now: now, unit: unit)
        self.currentInsights = computed
        return computed
    }

    func invalidateInsights() {
        self.currentInsights = nil
    }

    func selectLocation(_ location: SavedLocation?) {
        locationsManager.selectLocation(location)
        self.selectedLocation = locationsManager.selectedLocation
        self.currentLoadedWeather = nil
        activeTask?.cancel()

        let requestId = UUID()
        self.latestRequestId = requestId
        self.isRefreshing = false
        self.state = .loading(isSilent: false)

        let target = locationsManager.selectedLocation
        let task = Task { @MainActor [weak self] in
            guard let self = self else { return }
            await self.performLoad(force: true, requestId: requestId, targetLocation: target)
        }
        self.activeTask = task
    }

    func loadWeather(force: Bool = false) async {
        // Switching tabs or calling when already loaded without force makes zero calls
        if !force, case .loaded = state {
            return
        }

        // Debounce concurrent non-forced loads by waiting for in-flight task
        if !force, case .loading = state {
            await activeTask?.value
            return
        }

        // Cancel previous in-flight task
        activeTask?.cancel()

        let requestId = UUID()
        self.latestRequestId = requestId

        let hasPreviousWeather = (currentLoadedWeather != nil)
        if hasPreviousWeather {
            self.isRefreshing = true
        } else {
            self.isRefreshing = false
            self.state = .loading(isSilent: false)
        }

        let task = Task { @MainActor [weak self] in
            guard let self = self else { return }
            await self.performLoad(force: force, requestId: requestId)
        }
        self.activeTask = task

        await task.value
    }

    private func fetchTargetWeather(force: Bool, locationToLoad: SavedLocation?) async throws -> Weather {
        if let selected = locationToLoad,
           !selected.isCurrentLocation,
           let lat = selected.latitude,
           let lon = selected.longitude {
            let clLocation = CLLocation(latitude: lat, longitude: lon)
            let subtitle = selected.regionName.isEmpty ? "Selected city" : selected.regionName
            let fetched = try await getWeatherUseCase.execute(
                for: clLocation,
                cityName: selected.cityName,
                subtitle: subtitle,
                locationStatus: .savedCity
            )
            return fetched.withStatus(.savedCity)
        }

        let userLoc: CLLocation?
        if locationService.isAuthorized {
            do {
                userLoc = try await locationService.requestCurrentLocation(force: force)
            } catch {
                logger.error("Failed to obtain current location for refresh: \(error.localizedDescription)")
                userLoc = nil
            }
        } else {
            userLoc = nil
        }

        if let loc = userLoc {
            let matchedCity = locationService.matchSavedOrPresetCity(for: loc, savedLocations: locationsManager.locations)
            let fallbackCity = matchedCity ?? "Current Location"
            let initialSubtitle = locationService.isReducedAccuracy ? "Approximate location" : "Current location"
            let fetched = try await getWeatherUseCase.execute(
                for: loc,
                cityName: fallbackCity,
                subtitle: initialSubtitle,
                locationStatus: .live
            )
            return fetched.withStatus(.live)
        }
        return try await getWeatherUseCase.execute()
    }

    private func performLoad(force: Bool, requestId: UUID, targetLocation: SavedLocation? = nil) async {
        let previousWeather = self.currentLoadedWeather

        do {
            let weather = try await fetchTargetWeather(force: force, locationToLoad: targetLocation ?? selectedLocation)

            guard !Task.isCancelled, self.latestRequestId == requestId else {
                return
            }

            var banner: BannerType?
            if weather.isCached {
                let timeStr = formatTime(weather.fetchTimestamp)
                banner = .cached(lastUpdated: timeStr)
            } else if let copy = weather.locationStatus.bannerCopy {
                banner = .locationFallback(message: copy, action: weather.locationStatus.bannerAction)
            }

            self.currentLoadedWeather = weather
            self.currentInsights = HomeInsights(weather: weather)
            self.isRefreshing = false
            self.state = .loaded(weather: weather, banner: banner)

            if let coordinator = self.refreshCoordinator {
                await coordinator.handleSuccessfulRefresh(weather)
            }
        } catch {
            guard !Task.isCancelled, self.latestRequestId == requestId else {
                return
            }

            self.isRefreshing = false
            let errMsg = error.localizedDescription
            let isRetryable = (error as? WeatherServiceError)?.isRetryable ?? true

            // Keep previous weather on screen if refresh fails
            if let prev = previousWeather {
                self.currentLoadedWeather = prev
                self.state = .loaded(weather: prev, banner: .refreshFailed(reason: errMsg))
                return
            }

            if let cached = fallbackCachedRecord() {
                let timeStr = formatTime(cached.savedAt)
                let cachedWeather = cached.weather.asCached(isCached: true)
                self.currentLoadedWeather = cachedWeather
                self.state = .loaded(weather: cachedWeather, banner: .offline(lastUpdated: timeStr))
                return
            }

            self.state = .error(message: errMsg, isRetryable: isRetryable)
        }
    }

    func refreshWeather() async {
        await loadWeather(force: true)
    }

    private func buildCacheKey(cityOverride: String? = nil) -> String {
        let cityName: String
        let coordinate: (lat: Double, lon: Double)?
        if let selected = selectedLocation {
            cityName = cityOverride ?? selected.cityName
            coordinate = selected.latitude.flatMap { lat in selected.longitude.map { (lat: lat, lon: $0) } }
        } else {
            cityName = cityOverride ?? locationService.currentCityName
            coordinate = locationService.currentLocation.map { (lat: $0.coordinate.latitude, lon: $0.coordinate.longitude) }
        }
        return cacheManager.cacheKey(for: cityName, coordinate: coordinate)
    }

    private func fallbackCachedRecord() -> CachedWeatherRecord? {
        if let primary = cacheManager.load(key: buildCacheKey(), allowExpired: true) {
            return primary
        }
        guard isCurrentLocation else { return nil }
        return cacheManager.load(key: buildCacheKey(cityOverride: "Current Location"), allowExpired: true)
    }

    func updateDisplayedCityName(_ newCity: String, subtitle: String? = nil) {
        guard isCurrentLocation else { return }
        guard let current = self.currentLoadedWeather else { return }
        guard current.cityName != newCity, !newCity.isEmpty else { return }
        let updated = current.withCityName(newCity, subtitle: subtitle)
        self.currentLoadedWeather = updated
        if case .loaded(_, let banner) = self.state {
            self.state = .loaded(weather: updated, banner: banner)
        }
    }

    func retryLocation() async {
        await loadWeather(force: true)
    }

    func openSettings() {
        openSettingsAction?()
    }

    private func formatTime(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
