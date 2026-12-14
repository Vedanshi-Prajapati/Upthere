import Foundation
#if canImport(UIKit)
import UIKit
#endif

@MainActor
final class AppContainer {
    static let shared = AppContainer()

    let unitPreferences: UnitPreferences
    let weatherFormatter: WeatherFormatter
    let locationService: LocationService
    let locationsManager: SavedLocationsManager
    let weatherRepository: any WeatherRepository
    let getWeatherUseCase: any GetWeatherUseCaseProtocol

    let settingsViewModel: SettingsViewModel
    let homeViewModel: HomeViewModel
    let backgroundRefreshManager: BackgroundWeatherRefreshManager

    init(
        unitPreferences: UnitPreferences? = nil,
        weatherRepository: (any WeatherRepository)? = nil,
        locationService: LocationService? = nil,
        locationsManager: SavedLocationsManager? = nil,
        notificationScheduler: (any NotificationSchedulerProtocol)? = nil
    ) {
        let prefs = unitPreferences ?? UnitPreferences()
        self.unitPreferences = prefs
        self.weatherFormatter = WeatherFormatter(preferences: prefs)

        let locService = locationService ?? .shared
        self.locationService = locService

        let locManager = locationsManager ?? .shared
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-selectCurrentLocation") {
            locManager.selectLocation(nil)
        }
        #endif
        self.locationsManager = locManager

        let repository = Self.makeRepository(weatherRepository: weatherRepository, locationService: locService)
        self.weatherRepository = repository
        let useCase = GetWeatherUseCase(repository: repository)
        self.getWeatherUseCase = useCase
        let scheduler = notificationScheduler ?? NotificationScheduler.shared

        self.settingsViewModel = SettingsViewModel(
            unitPreferences: prefs,
            locationService: locService,
            notificationScheduler: scheduler
        )
        let coordinator = WeatherRefreshCoordinator(
            widgetSnapshotWriter: WidgetSnapshotStore.shared,
            spotlightIndexer: SpotlightService.shared,
            rainActivityUpdater: RainActivityManager.shared,
            notificationScheduler: scheduler,
            fetchMetrics: AppSignposts.shared,
            defaults: AppGroup.defaults
        )

        self.homeViewModel = HomeViewModel(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            cacheManager: WeatherCacheManager.shared,
            locationsManager: locManager,
            locationService: locService,
            defaults: AppGroup.defaults,
            openSettingsAction: Self.openAppSettings
        )

        self.backgroundRefreshManager = BackgroundWeatherRefreshManager(
            getWeatherUseCase: useCase,
            refreshCoordinator: coordinator,
            locationsManager: locManager
        )
    }

    private static func openAppSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
        #endif
    }

    private static func makeRepository(
        weatherRepository: (any WeatherRepository)?,
        locationService: LocationService
    ) -> any WeatherRepository {
        #if DEBUG
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if isTesting || ProcessInfo.processInfo.arguments.contains("-useMockRepository") {
            return makeMockRepository()
        }
        #endif
        return weatherRepository ?? WeatherKitWeatherRepository(locationService: locationService)
    }

    #if DEBUG
    private static func makeMockRepository() -> MockWeatherRepository {
        guard let condIdx = ProcessInfo.processInfo.arguments.firstIndex(of: "-mockCondition"),
              condIdx + 1 < ProcessInfo.processInfo.arguments.count else {
            return MockWeatherRepository(delayNanoseconds: 0)
        }
        let condName = ProcessInfo.processInfo.arguments[condIdx + 1]
        let (condition, symbol): (String, String) = {
            switch condName.lowercased() {
            case "clear", "sunny", "clearday": return ("Sunny", "sun.max.fill")
            case "partlycloudy": return ("Partly Cloudy", "cloud.sun.fill")
            case "rain", "rainy": return ("Heavy Rain", "cloud.rain.fill")
            case "snow", "snowy": return ("Brisk Snow", "snowflake")
            case "fog", "cloudy", "overcast": return ("Dense Fog", "cloud.fog.fill")
            case "night": return ("Clear Night", "moon.stars.fill")
            default: return (condName, "cloud.sun.fill")
            }
        }()
        return MockWeatherRepository(
            mockWeather: MockWeatherRepository.makeWeather(condition: condition, symbolName: symbol),
            delayNanoseconds: 0
        )
    }
    #endif

    func makeHomeViewModel() -> HomeViewModel {
        homeViewModel
    }
}
