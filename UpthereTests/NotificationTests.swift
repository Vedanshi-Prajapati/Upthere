import Testing
import Foundation
import CoreLocation
import AppIntents
import SwiftUI
import WidgetKit
@testable import Upthere

@Suite("Notification Tests")
@MainActor
struct NotificationTests {

    private func makeTestWeather(
        cityName: String = "Ghaziabad",
        locationSubtitle: String = "Uttar Pradesh",
        temperature: Double = 20,
        condition: String = "Partly Cloudy",
        symbolName: String = "cloud.sun.fill",
        description: String = "",
        chanceOfRain: Int = 0,
        alert: WeatherAlert? = nil,
        hourly: [HourlyWeather]? = nil,
        now: Date = Date()
    ) -> Weather {
        let base = MockWeatherRepository.makeGhaziabadWeather()
        return Weather(
            cityName: cityName,
            locationSubtitle: locationSubtitle,
            temperature: temperature,
            condition: condition,
            highTemperature: temperature + 4,
            lowTemperature: temperature - 4,
            feelsLike: temperature,
            weatherSymbolName: symbolName,
            description: description,
            humidity: chanceOfRain >= 50 ? 85 : 45,
            dewPoint: temperature - 4,
            windSpeed: 10,
            windDirection: "NW",
            precipitationChance: chanceOfRain,
            uvIndex: 2,
            uvDescription: "Low",
            visibility: 8,
            visibilityDescription: "Good",
            pressure: 1012,
            pressureTrend: "Steady",
            alert: alert,
            hourlyForecast: hourly ?? base.hourlyForecast,
            dailyForecast: base.dailyForecast,
            rainWindow: chanceOfRain > 0 ? base.rainWindow : nil,
            warmingInsight: base.warmingInsight,
            chanceOfRain: chanceOfRain,
            sunrise: base.sunrise,
            sunset: base.sunset,
            fetchTimestamp: now,
            isCached: false
        )
    }

    @Test("Severe weather alert scheduled once per alert id")
    func severeWeatherAlertScheduledOnce() async {
        let fakeScheduler = FakeNotificationScheduler()
        let now = Date()
        let alert = WeatherAlert(
            id: "tornado-alert-001",
            source: "NWS",
            title: "Tornado Warning",
            validUntil: "Until 6:00 PM",
            details: "Take shelter immediately.",
            severity: "extreme",
            expirationDate: now.addingTimeInterval(3600)
        )
        let weatherWithAlert = makeTestWeather(
            cityName: "Dallas",
            locationSubtitle: "Texas",
            temperature: 24,
            condition: "Thunderstorm",
            symbolName: "cloud.bolt.rain.fill",
            description: "Severe storm",
            chanceOfRain: 90,
            alert: alert,
            now: now
        )

        await fakeScheduler.handleWeatherRefresh(
            weather: weatherWithAlert,
            rainAlertsEnabled: false,
            severeAlertsEnabled: true,
            now: now
        )

        let severeId = "\(NotificationScheduler.severeAlertIdPrefix)tornado-alert-001"
        #expect(fakeScheduler.scheduledRequests.count == 1)
        #expect(fakeScheduler.scheduledRequests.first?.id == severeId)
        #expect(fakeScheduler.scheduledRequests.first?.title == "Tornado Warning")
        #expect(fakeScheduler.scheduledRequests.first?.fireDate == nil, "Severe alerts should be immediate")

        await fakeScheduler.handleWeatherRefresh(
            weather: weatherWithAlert,
            rainAlertsEnabled: false,
            severeAlertsEnabled: true,
            now: now.addingTimeInterval(300)
        )
        #expect(fakeScheduler.scheduledRequests.count == 1, "Alert should be scheduled once per alert id")
    }

    @Test("Rain alert scheduled and rescheduled without duplication")
    func rainAlertRescheduledNotDuplicated() async {
        let fakeScheduler = FakeNotificationScheduler()
        let now = Date()
        let rainStart = now.addingTimeInterval(3600)
        let rainHour = HourlyWeather(
            date: rainStart,
            temperature: 16,
            precipitationChance: 0.85,
            precipitationAmount: 3.0,
            symbolName: "cloud.rain.fill"
        )
        let rainWeather = makeTestWeather(
            cityName: "Seattle",
            locationSubtitle: "Washington",
            temperature: 15,
            condition: "Rain",
            symbolName: "cloud.rain.fill",
            description: "Rain likely",
            chanceOfRain: 85,
            hourly: [rainHour],
            now: now
        )

        await fakeScheduler.handleWeatherRefresh(weather: rainWeather, rainAlertsEnabled: true, severeAlertsEnabled: false, now: now)

        let rainRequests = fakeScheduler.scheduledRequests.filter { $0.id == NotificationScheduler.rainAlertId }
        #expect(rainRequests.count == 1)
        #expect(rainRequests.first?.fireDate == rainStart.addingTimeInterval(-15 * 60))

        await fakeScheduler.handleWeatherRefresh(
            weather: rainWeather,
            rainAlertsEnabled: true,
            severeAlertsEnabled: false,
            now: now.addingTimeInterval(300)
        )

        let afterSecond = fakeScheduler.scheduledRequests.filter { $0.id == NotificationScheduler.rainAlertId }
        #expect(afterSecond.count == 1, "Rescheduled notification must replace previous, not duplicate")
        #expect(fakeScheduler.cancelledIds.contains(NotificationScheduler.rainAlertId), "Should cancel previous rain alert on refresh")
    }

    @Test("Rain alert cancelled when rain disappears")
    func rainAlertCancelledWhenRainDisappears() async {
        let fakeScheduler = FakeNotificationScheduler()
        let now = Date()
        let rainStart = now.addingTimeInterval(3600)
        let rainHour = HourlyWeather(
            date: rainStart,
            temperature: 16,
            precipitationChance: 0.80,
            precipitationAmount: 2.0,
            symbolName: "cloud.rain.fill"
        )
        let rainWeather = makeTestWeather(
            cityName: "London",
            locationSubtitle: "UK",
            temperature: 15,
            condition: "Rain",
            symbolName: "cloud.rain.fill",
            description: "Rain",
            chanceOfRain: 80,
            hourly: [rainHour],
            now: now
        )
        await fakeScheduler.handleWeatherRefresh(weather: rainWeather, rainAlertsEnabled: true, severeAlertsEnabled: false, now: now)
        #expect(fakeScheduler.scheduledRequests.contains { $0.id == NotificationScheduler.rainAlertId })

        let clearHour = HourlyWeather(
            date: rainStart,
            temperature: 18,
            precipitationChance: 0.05,
            precipitationAmount: 0.0,
            symbolName: "sun.max.fill"
        )
        let clearWeather = makeTestWeather(
            cityName: "London",
            locationSubtitle: "UK",
            temperature: 17,
            condition: "Clear",
            symbolName: "sun.max.fill",
            description: "Sunny",
            chanceOfRain: 5,
            hourly: [clearHour],
            now: now.addingTimeInterval(600)
        )
        await fakeScheduler.handleWeatherRefresh(
            weather: clearWeather,
            rainAlertsEnabled: true,
            severeAlertsEnabled: false,
            now: now.addingTimeInterval(600)
        )

        #expect(
            !fakeScheduler.scheduledRequests.contains { $0.id == NotificationScheduler.rainAlertId },
            "Rain alert should be cancelled when rain disappears"
        )
    }

    @Test("Nothing scheduled when notification toggles are off")
    func nothingScheduledWhenTogglesAreOff() async {
        let fakeScheduler = FakeNotificationScheduler()
        let now = Date()
        let rainHour = HourlyWeather(
            date: now.addingTimeInterval(3600),
            temperature: 16,
            precipitationChance: 0.90,
            precipitationAmount: 4.0,
            symbolName: "cloud.heavyrain.fill"
        )
        let alert = WeatherAlert(
            id: "flood-alert-002",
            source: "NWS",
            title: "Flash Flood Warning",
            validUntil: "Until 8 PM",
            details: "Move to higher ground.",
            severity: "severe",
            expirationDate: now.addingTimeInterval(7200)
        )
        let rainyAlertWeather = makeTestWeather(
            cityName: "Miami",
            locationSubtitle: "Florida",
            temperature: 25,
            condition: "Heavy Rain",
            symbolName: "cloud.heavyrain.fill",
            description: "Stormy",
            chanceOfRain: 90,
            alert: alert,
            hourly: [rainHour],
            now: now
        )

        await fakeScheduler.handleWeatherRefresh(
            weather: rainyAlertWeather,
            rainAlertsEnabled: false,
            severeAlertsEnabled: false,
            now: now
        )
        #expect(fakeScheduler.scheduledRequests.isEmpty, "Nothing should be scheduled when toggles are off")
    }

    @Test("Permission requested only when user first turns notification toggle on and denied shows banner")
    func permissionRequestedWhenToggleTurnedOn() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        let fakeScheduler = FakeNotificationScheduler(
            authorizationStatus: .notDetermined,
            requestAuthorizationResult: false
        )
        let vm = SettingsViewModel(defaults: mockDefaults, notificationScheduler: fakeScheduler)
        #expect(fakeScheduler.requestAuthorizationCallCount == 0, "No permission request until user turns a toggle on")
        #expect(vm.rainAlertsEnabled == false)

        await vm.setRainAlerts(true)
        #expect(fakeScheduler.requestAuthorizationCallCount == 1, "Permission must be requested when toggle is turned on")
        #expect(vm.notificationsDenied == true, "Denied permission must update notificationsDenied flag")
        #expect(vm.rainAlertsEnabled == false, "Toggle must remain off when permission is denied")

        let grantedScheduler = FakeNotificationScheduler(
            authorizationStatus: .notDetermined,
            requestAuthorizationResult: true
        )
        let vmGranted = SettingsViewModel(defaults: mockDefaults, notificationScheduler: grantedScheduler)
        await vmGranted.setRainAlerts(true)
        #expect(grantedScheduler.requestAuthorizationCallCount == 1)
        #expect(vmGranted.notificationsDenied == false)
        #expect(vmGranted.rainAlertsEnabled == true)
        #expect(mockDefaults.bool(forKey: AppGroup.rainAlertsKey) == true)
    }

    @Test("HomeViewModel schedules rain notification on successful weather refresh")
    func homeViewModelSchedulesRainNotificationOnRefresh() async {
        let (mockDefaults, suiteName) = makeIsolatedDefaults()
        defer { mockDefaults.removePersistentDomain(forName: suiteName) }

        mockDefaults.set(true, forKey: AppGroup.rainAlertsKey)
        let fakeScheduler = FakeNotificationScheduler()
        let now = Date()
        let rainHour = HourlyWeather(
            date: now.addingTimeInterval(3600),
            temperature: 17,
            precipitationChance: 0.9,
            precipitationAmount: 4.0,
            symbolName: "cloud.rain.fill"
        )
        let rainWeather = makeTestWeather(
            condition: "Rain",
            symbolName: "cloud.rain.fill",
            chanceOfRain: 90,
            hourly: [rainHour],
            now: now
        )

        let repo = MockWeatherRepository(mockWeather: rainWeather, delayNanoseconds: 0)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(
            getWeatherUseCase: useCase,
            notificationScheduler: fakeScheduler,
            defaults: mockDefaults
        )

        await vm.loadWeather()

        let rainRequests = fakeScheduler.scheduledRequests.filter { $0.id == NotificationScheduler.rainAlertId }
        #expect(rainRequests.count == 1, "HomeViewModel should trigger rain notification scheduling after successful refresh")
    }

    @Test("Repeated refreshes within 15 minutes of rain deduplicate immediate rain alert")
    func repeatedRefreshesWithinFifteenMinutesDeduplicateRainAlert() async {
        let fakeScheduler = FakeNotificationScheduler()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let rainHour = HourlyWeather(
            date: now.addingTimeInterval(10 * 60),
            temperature: 19,
            precipitationChance: 0.85,
            precipitationAmount: 3.0,
            symbolName: "cloud.rain.fill"
        )
        let weather = makeTestWeather(
            cityName: "Ghaziabad",
            condition: "Rain",
            symbolName: "cloud.rain.fill",
            chanceOfRain: 85,
            hourly: [rainHour],
            now: now
        )

        await fakeScheduler.handleWeatherRefresh(
            weather: weather,
            rainAlertsEnabled: true,
            severeAlertsEnabled: false,
            now: now
        )
        await fakeScheduler.handleWeatherRefresh(
            weather: weather,
            rainAlertsEnabled: true,
            severeAlertsEnabled: false,
            now: now.addingTimeInterval(180)
        )

        #expect(fakeScheduler.scheduledRequests.count == 1, "Immediate rain alert must fire only once per rain window")
    }
}
