import Testing
import Foundation
import CoreLocation
import AppIntents
import SwiftUI
import WidgetKit
@testable import Upthere

@Suite("HomeViewModel Tests")
@MainActor
struct HomeViewModelTests {

    // MARK: - 1. First launch with location permission granted
    @Test("First launch with location permission granted loads weather")
    func firstLaunchPermissionGranted() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase, locationsManager: locManager)

        await vm.loadWeather()

        guard case .loaded(let weather, _) = vm.state else {
            Issue.record("State was not .loaded")
            return
        }
        #expect(!weather.cityName.isEmpty, "Weather loaded successfully for device location")
    }


    // MARK: - 2. First launch with permission denied and Ghaziabad fallback
    @Test("First launch with permission denied falls back to Ghaziabad")
    func firstLaunchPermissionDeniedGhaziabadFallback() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let base = MockWeatherRepository.makeGhaziabadWeather()
        let fallbackWeather = Weather(
            cityName: "Ghaziabad",
            locationSubtitle: "Default location · Uttar Pradesh, India",
            temperature: base.temperature,
            condition: base.condition,
            highTemperature: base.highTemperature,
            lowTemperature: base.lowTemperature,
            feelsLike: base.feelsLike,
            weatherSymbolName: base.weatherSymbolName,
            description: base.description,
            humidity: base.humidity,
            dewPoint: base.dewPoint,
            windSpeed: base.windSpeed,
            windDirection: base.windDirection,
            precipitationChance: base.precipitationChance,
            uvIndex: base.uvIndex,
            uvDescription: base.uvDescription,
            visibility: base.visibility,
            visibilityDescription: base.visibilityDescription,
            pressure: base.pressure,
            pressureTrend: base.pressureTrend,
            alert: nil,
            hourlyForecast: base.hourlyForecast,
            dailyForecast: base.dailyForecast,
            rainWindow: base.rainWindow,
            warmingInsight: base.warmingInsight,
            chanceOfRain: base.chanceOfRain,
            sunrise: base.sunrise,
            sunset: base.sunset,
            fetchTimestamp: Date(),
            isCached: false,
            locationStatus: .denied
        )

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository(mockWeather: fallbackWeather)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            cacheManager: cache,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)

        #expect(vm.displayedWeather?.cityName == "Ghaziabad")
        if case .loaded(let weather, let banner) = vm.state {
            #expect(weather.cityName == "Ghaziabad")
            #expect(banner == .locationFallback(message: "Location access is off. Using Ghaziabad. Open Settings", action: .openSettings))
        } else {
            Issue.record("Expected .loaded state with locationFallback banner")
        }
    }


    // MARK: - 3. Permission revoked after previously being granted
    @Test("Permission revoked after previously being granted preserves previous weather with failure banner")
    func permissionRevokedAfterGranted() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let initialWeather = MockWeatherRepository.makeGhaziabadWeather()
        let repo = MockWeatherRepository(mockWeather: initialWeather)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            cacheManager: cache,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        // 1. Initial successful weather fetch
        await vm.loadWeather(force: true)
        #expect(vm.displayedWeather?.cityName == "Ghaziabad")

        // 2. Permission is now revoked, subsequent refresh fails with permissionDenied
        repo.errorToThrow = LocationServiceError.permissionDenied
        await vm.loadWeather(force: true)

        // 3. View model keeps existing weather on screen and transitions banner to refreshFailed
        #expect(vm.displayedWeather?.cityName == "Ghaziabad", "Previously loaded weather must remain visible")
        #expect(vm.isRefreshing == false)
        if case .loaded(let weather, let banner) = vm.state {
            #expect(weather.cityName == "Ghaziabad")
            if case .refreshFailed(let reason) = banner {
                #expect(reason.contains("denied"))
            } else {
                Issue.record("Expected .refreshFailed banner on permission revocation")
            }
        } else {
            Issue.record("Expected state to stay .loaded with previous weather")
        }
    }


    // MARK: - 4. Location services disabled
    @Test("Location services disabled causes view model to enter retryable error state")
    func locationServicesDisabled() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        repo.errorToThrow = LocationServiceError.servicesDisabled
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            cacheManager: cache,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)

        guard case .error(let message, let isRetryable) = vm.state else {
            Issue.record("Expected view model to enter error state when location services are disabled")
            return
        }
        #expect(!message.isEmpty)
        #expect(isRetryable == true, "Location service errors should be retryable in view model state")
        #expect(vm.displayedWeather == nil)
        #expect(vm.isRefreshing == false)
    }


    // MARK: - 5. Manual city selection survives app restart
    @Test("Manual city selection survives app restart")
    func manualCitySelectionSurvivesRestart() {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let manager1 = SavedLocationsManager(defaults: mockDefaults)
        let customCity = SavedLocation(
            cityName: "Kyoto", regionName: "Japan", condition: "Clear",
            isCurrentLocation: false, latitude: 35.0116, longitude: 135.7681
        )
        manager1.addLocation(customCity)
        manager1.selectLocation(customCity)

        let manager2 = SavedLocationsManager(defaults: mockDefaults)
        let selected = manager2.selectedLocation

        #expect(selected?.cityName == "Kyoto")
        #expect(selected?.latitude == 35.0116)
    }


    // MARK: - 6. Offline launch with cached data
    @Test("Offline launch with cached data loads cached weather")
    func offlineLaunchWithCachedData() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let baseWeather = MockWeatherRepository.makeGhaziabadWeather()
        let mockWeather = Weather(
            cityName: "Sydney",
            locationSubtitle: "New South Wales, Australia",
            temperature: 22.0,
            condition: "Sunny",
            highTemperature: 26.0,
            lowTemperature: 16.0,
            feelsLike: 22.0,
            weatherSymbolName: "sun.max.fill",
            description: "Sunny and clear",
            humidity: 50,
            dewPoint: 12,
            windSpeed: 15,
            windDirection: "SE",
            precipitationChance: 0,
            uvIndex: 5,
            uvDescription: "Moderate",
            visibility: 10,
            visibilityDescription: "Good",
            pressure: 1015,
            pressureTrend: "Steady",
            alert: nil,
            hourlyForecast: baseWeather.hourlyForecast,
            dailyForecast: baseWeather.dailyForecast,
            rainWindow: nil,
            warmingInsight: "",
            chanceOfRain: 0,
            sunrise: "6:00 AM",
            sunset: "6:00 PM"
        )
        let currentCity = LocationService.shared.currentCityName
        cache.save(weather: mockWeather, key: cache.cacheKey(for: currentCity))

        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        repo.errorToThrow = WeatherServiceError.offline
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase, cacheManager: cache, locationsManager: locManager)

        await vm.loadWeather(force: true)

        guard case .loaded(let weather, let banner) = vm.state else {
            Issue.record("State was not .loaded with cached data")
            return
        }

        let isOfflineBanner: Bool
        if case .offline = banner { isOfflineBanner = true } else { isOfflineBanner = false }
        #expect(weather.isCached || isOfflineBanner)
    }


    // MARK: - 7. Offline launch without cached data
    @Test("Offline launch without cached data enters retryable error state")
    func offlineLaunchWithoutCachedData() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        repo.errorToThrow = WeatherServiceError.offline
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase, cacheManager: cache)

        await vm.loadWeather(force: true)

        guard case .error(let message, let isRetryable) = vm.state else {
            Issue.record("Did not enter error state")
            return
        }
        #expect(!message.isEmpty)
        #expect(isRetryable)
    }


    // MARK: - 8. Weather API timeout
    @Test("Weather API timeout causes view model to enter retryable error state")
    func weatherApiTimeout() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        repo.errorToThrow = WeatherServiceError.timeout
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            cacheManager: cache,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)

        guard case .error(let message, let isRetryable) = vm.state else {
            Issue.record("Expected view model to enter error state on API timeout")
            return
        }
        #expect(!message.isEmpty)
        #expect(isRetryable == true, "Weather API timeout must be retryable in view model state")
        #expect(vm.displayedWeather == nil)
        #expect(vm.isRefreshing == false)
    }


    // MARK: - 9. API returns an authorization error
    @Test("API authorization error causes view model to enter non-retryable error state")
    func apiAuthorizationError() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let cache = WeatherCacheManager(defaults: mockDefaults)
        let locManager = SavedLocationsManager(defaults: mockDefaults)
        let repo = MockWeatherRepository()
        repo.errorToThrow = WeatherServiceError.unauthorized
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            cacheManager: cache,
            locationsManager: locManager,
            defaults: mockDefaults
        )

        await vm.loadWeather(force: true)

        guard case .error(let message, let isRetryable) = vm.state else {
            Issue.record("Expected view model to enter error state on authorization error")
            return
        }
        #expect(!message.isEmpty)
        #expect(isRetryable == false, "Weather API authorization error must be non-retryable in view model state")
        #expect(vm.displayedWeather == nil)
        #expect(vm.isRefreshing == false)
    }
}
