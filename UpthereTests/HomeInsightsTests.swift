import Testing
import Foundation
@testable import Upthere

@Suite("HomeInsights Tests")
@MainActor
struct HomeInsightsTests {

    @Test("HomeInsights computes rain insight and precipitation status correctly")
    func homeInsightsRainAndPrecipitation() {
        let weather = MockWeatherRepository.makeGhaziabadWeather()
        let insights = HomeViewModel.HomeInsights(weather: weather)

        #expect(insights.rainInsight != nil)
        #expect(insights.rainInsight?.title == "Heavy rain expected")
        #expect(insights.hasPrecipitationInNext24Hours == true)
        #expect(!insights.warmingSummary.isEmpty)
    }

    @Test("HomeInsights handles dry weather with no rain window")
    func homeInsightsDryWeather() {
        let base = MockWeatherRepository.makeGhaziabadWeather()
        let dryHourly = base.hourlyForecast.map { h in
            HourlyWeather(
                date: h.date,
                temperature: 25.0,
                feelsLike: 25.0,
                precipitationChance: 0.0,
                precipitationAmount: 0.0,
                windSpeed: 5,
                windGust: 8,
                uvIndex: 2,
                cloudCover: 0.1,
                symbolName: "sun.max.fill",
                isDaylight: true
            )
        }

        let dryWeather = Weather(
            cityName: "DryCity",
            locationSubtitle: "Dry region",
            temperature: 25,
            condition: "Clear",
            highTemperature: 28,
            lowTemperature: 20,
            feelsLike: 25,
            weatherSymbolName: "sun.max.fill",
            description: "Clear and sunny",
            humidity: 30,
            dewPoint: 10,
            windSpeed: 5,
            windDirection: "N",
            precipitationChance: 0,
            uvIndex: 2,
            uvDescription: "Low",
            visibility: 10,
            visibilityDescription: "Clear",
            pressure: 1013,
            pressureTrend: "Steady",
            alert: nil,
            hourlyForecast: dryHourly,
            dailyForecast: base.dailyForecast,
            rainWindow: nil,
            warmingInsight: "Stable temperatures expected",
            chanceOfRain: 0,
            sunrise: base.sunrise,
            sunset: base.sunset,
            fetchTimestamp: Date(),
            isCached: false,
            locationStatus: .live
        )

        let insights = HomeViewModel.HomeInsights(weather: dryWeather)
        #expect(insights.rainInsight == nil)
        #expect(insights.hasPrecipitationInNext24Hours == false)
    }

    @Test("HomeViewModel caches and reuses HomeInsights for the same weather")
    func homeViewModelCachesInsights() {
        let weather = MockWeatherRepository.makeGhaziabadWeather()
        let repo = MockWeatherRepository(mockWeather: weather)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        let first = vm.homeInsights(for: weather)
        let second = vm.homeInsights(for: weather)
        #expect(first == second)
    }

    @Test("HomeInsights recomputes when time passes and updates rain state")
    func homeInsightsRecomputesWhenNowMovesForward() {
        let t0 = Date(timeIntervalSince1970: 1700000000)
        let hourly: [HourlyWeather] = [
            HourlyWeather(
                date: t0.addingTimeInterval(3600),
                temperature: 20.0,
                precipitationChance: 0.8,
                precipitationAmount: 3.0,
                symbolName: "cloud.rain.fill"
            ),
            HourlyWeather(
                date: t0.addingTimeInterval(7200),
                temperature: 19.0,
                precipitationChance: 0.7,
                precipitationAmount: 2.0,
                symbolName: "cloud.rain.fill"
            )
        ]

        let base = MockWeatherRepository.makeGhaziabadWeather()
        let testWeather = Weather(
            cityName: "TestRain",
            locationSubtitle: "Region",
            temperature: 20,
            condition: "Rain",
            highTemperature: 22,
            lowTemperature: 18,
            feelsLike: 20,
            weatherSymbolName: "cloud.rain.fill",
            description: "Rainy",
            hourlyForecast: hourly,
            dailyForecast: base.dailyForecast
        )

        let repo = MockWeatherRepository(mockWeather: testWeather)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        let initialInsights = vm.homeInsights(for: testWeather, now: t0)
        #expect(initialInsights.rainInsight?.isRainWithinTwoHours == true)

        let futureNow = t0.addingTimeInterval(4 * 3600)
        let updatedInsights = vm.homeInsights(for: testWeather, now: futureNow)

        #expect(updatedInsights.rainInsight?.isRainWithinTwoHours == false)
        #expect(initialInsights != updatedInsights)
    }

    @Test("HomeInsights recomputes when temperature unit changes")
    func homeInsightsRecomputesOnUnitChange() {
        let weather = MockWeatherRepository.makeGhaziabadWeather()
        let repo = MockWeatherRepository(mockWeather: weather)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        let cInsights = vm.homeInsights(for: weather, unit: .celsius)
        let fInsights = vm.homeInsights(for: weather, unit: .fahrenheit)

        #expect(cInsights.unit == .celsius)
        #expect(fInsights.unit == .fahrenheit)
        #expect(cInsights != fInsights)
    }

    @Test("invalidateInsights clears cached insights")
    func invalidateInsightsClearsCache() {
        let weather = MockWeatherRepository.makeGhaziabadWeather()
        let repo = MockWeatherRepository(mockWeather: weather)
        let useCase = GetWeatherUseCase(repository: repo)
        let vm = HomeViewModel(getWeatherUseCase: useCase)

        _ = vm.homeInsights(for: weather)
        #expect(vm.currentInsights != nil)

        vm.invalidateInsights()
        #expect(vm.currentInsights == nil)
    }
}

