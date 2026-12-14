import CoreLocation
import Foundation
import Testing
@testable import Upthere

@Suite("CommutePlannerViewModel Tests")
struct CommutePlannerViewModelTests {
    private func makeHourly(date: Date, temp: Double, rainChance: Double, wind: Double) -> HourlyWeather {
        HourlyWeather(
            date: date,
            temperature: temp,
            feelsLike: temp,
            precipitationChance: rainChance,
            precipitationAmount: rainChance > 0.4 ? 2.5 : 0.0,
            windSpeed: wind,
            windGust: wind + 5,
            uvIndex: 3,
            cloudCover: rainChance,
            symbolName: rainChance >= 0.5 ? "cloud.rain.fill" : "sun.max.fill",
            isDaylight: true
        )
    }

    @Test("Evaluator selects wetRoute verdict when any leg exceeds 50% rain chance")
    func evaluatorWetRouteVerdict() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            CommuteSample(coordinate: CLLocationCoordinate2D(latitude: 28.6, longitude: 77.4), eta: start, fraction: 0),
            CommuteSample(
                coordinate: CLLocationCoordinate2D(latitude: 28.5, longitude: 77.3),
                eta: start.addingTimeInterval(3600),
                fraction: 1
            )
        ]
        let hourly = [
            makeHourly(date: start, temp: 24, rainChance: 0.1, wind: 10),
            makeHourly(date: start.addingTimeInterval(3600), temp: 21, rainChance: 0.7, wind: 18)
        ]

        let summary = CommuteWeatherEvaluator.evaluate(samples: samples, hourlyForecast: hourly)

        #expect(summary != nil)
        #expect(summary?.verdict == .wetRoute)
        #expect(summary?.legs.count == 2)
        #expect(summary?.peakPrecipitationChance == 0.7)
        #expect(summary?.minTemperature == 21)
        #expect(summary?.maxTemperature == 24)
    }

    @Test("Selecting destination calculates route and produces commute plan")
    @MainActor
    func selectDestinationCalculatesPlan() async {
        let fakeRoute = FakeRouteProvider()
        let repo = MockWeatherRepository(delayNanoseconds: 0)
        let useCase = GetWeatherUseCase(repository: repo)
        let origin = CLLocationCoordinate2D(latitude: 28.6692, longitude: 77.4538)

        let vm = CommutePlannerViewModel(
            routeProvider: fakeRoute,
            getWeatherUseCase: useCase,
            coordinateProvider: { origin }
        )

        let destination = SavedLocation(
            cityName: "Noida",
            regionName: "Uttar Pradesh",
            condition: "Clear",
            latitude: 28.5355,
            longitude: 77.3910
        )

        await vm.selectDestination(destination, originWeather: nil)

        #expect(fakeRoute.callCount == 1)
        #expect(vm.errorMessage == nil)
        #expect(vm.planResult?.destinationName == "Noida")
        #expect(vm.planResult?.summary.legs.count == 4)
        #expect(vm.planResult?.travelTime == 1800)
    }

    @Test("Route provider failure clears previous plan and sets errorMessage")
    @MainActor
    func routeErrorSetsErrorMessage() async {
        let fakeRoute = FakeRouteProvider(errorToThrow: RouteError.noRouteFound)
        let repo = MockWeatherRepository(delayNanoseconds: 0)
        let useCase = GetWeatherUseCase(repository: repo)

        let vm = CommutePlannerViewModel(
            routeProvider: fakeRoute,
            getWeatherUseCase: useCase,
            coordinateProvider: { CLLocationCoordinate2D(latitude: 28.6, longitude: 77.4) }
        )

        let destination = SavedLocation(
            cityName: "Delhi",
            regionName: "Delhi",
            condition: "Clear",
            latitude: 28.6139,
            longitude: 77.2090
        )

        await vm.selectDestination(destination, originWeather: nil)

        #expect(vm.planResult == nil)
        #expect(vm.errorMessage == RouteError.noRouteFound.localizedDescription)
    }

    @Test("Clearing destination resets selection, planResult, and errorMessage")
    @MainActor
    func clearDestinationResetsState() async {
        let fakeRoute = FakeRouteProvider()
        let repo = MockWeatherRepository(delayNanoseconds: 0)
        let useCase = GetWeatherUseCase(repository: repo)

        let vm = CommutePlannerViewModel(
            routeProvider: fakeRoute,
            getWeatherUseCase: useCase,
            coordinateProvider: { CLLocationCoordinate2D(latitude: 28.6, longitude: 77.4) }
        )

        let destination = SavedLocation(
            cityName: "Noida",
            regionName: "Uttar Pradesh",
            condition: "Clear",
            latitude: 28.5355,
            longitude: 77.3910
        )

        await vm.selectDestination(destination, originWeather: nil)
        #expect(vm.planResult != nil)

        vm.clearDestination()
        #expect(vm.selectedDestination == nil)
        #expect(vm.planResult == nil)
        #expect(vm.errorMessage == nil)
    }

    @Test("Evaluator merges per-waypoint hourly forecasts along the commute route")
    func evaluatorUsesPerWaypointForecasts() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            CommuteSample(coordinate: CLLocationCoordinate2D(latitude: 28.6, longitude: 77.4), eta: start, fraction: 0.0),
            CommuteSample(
                coordinate: CLLocationCoordinate2D(latitude: 28.55, longitude: 77.35),
                eta: start.addingTimeInterval(900),
                fraction: 0.5
            ),
            CommuteSample(
                coordinate: CLLocationCoordinate2D(latitude: 28.5, longitude: 77.3),
                eta: start.addingTimeInterval(1800),
                fraction: 1.0
            )
        ]
        let originDry = [makeHourly(date: start, temp: 25, rainChance: 0.05, wind: 8)]
        let midStorm = [makeHourly(date: start.addingTimeInterval(900), temp: 20, rainChance: 0.85, wind: 22)]
        let destDry = [makeHourly(date: start.addingTimeInterval(1800), temp: 24, rainChance: 0.1, wind: 10)]

        let summary = CommuteWeatherEvaluator.evaluate(
            samples: samples,
            hourlyForecastsBySample: [originDry, midStorm, destDry]
        )

        #expect(summary?.verdict == .wetRoute)
        #expect(summary?.peakPrecipitationChance == 0.85)
        #expect(summary?.legs[0].precipitationChance == 0.05)
        #expect(summary?.legs[1].precipitationChance == 0.85)
        #expect(summary?.legs[2].precipitationChance == 0.1)
    }
}

