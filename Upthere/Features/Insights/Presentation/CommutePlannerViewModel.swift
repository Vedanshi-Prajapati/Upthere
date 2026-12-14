import CoreLocation
import Foundation
import Observation
import os

struct CommutePlanResult: Equatable, Sendable {
    let destinationName: String
    let travelTime: TimeInterval
    let distance: CLLocationDistance
    let routeName: String?
    let summary: CommuteWeatherSummary
}

@Observable
@MainActor
final class CommutePlannerViewModel {
    private static let fallbackCoordinate = CLLocationCoordinate2D(latitude: 28.6692, longitude: 77.4538)
    private let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "CommutePlanner")

    var selectedDestination: SavedLocation?
    var departureDate: Date = Date()
    private(set) var planResult: CommutePlanResult?
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    private var planGeneration = 0
    private let routeProvider: any RouteProviding
    private let getWeatherUseCase: any GetWeatherUseCaseProtocol
    private let coordinateProvider: @MainActor () -> CLLocationCoordinate2D?

    init(
        routeProvider: (any RouteProviding)? = nil,
        getWeatherUseCase: any GetWeatherUseCaseProtocol,
        locationService: LocationService? = nil,
        coordinateProvider: (@MainActor () -> CLLocationCoordinate2D?)? = nil
    ) {
        self.routeProvider = routeProvider ?? MapKitRouteProvider()
        self.getWeatherUseCase = getWeatherUseCase
        if let coordinateProvider {
            self.coordinateProvider = coordinateProvider
        } else if let locationService {
            self.coordinateProvider = { locationService.currentLocation?.coordinate }
        } else {
            self.coordinateProvider = { nil }
        }
    }

    func selectDestination(_ destination: SavedLocation, originWeather: Weather?) async {
        selectedDestination = destination
        await calculatePlan(originWeather: originWeather)
    }

    func updateDeparture(_ date: Date, originWeather: Weather?) async {
        departureDate = date
        guard selectedDestination != nil else { return }
        await calculatePlan(originWeather: originWeather)
    }

    func clearDestination() {
        selectedDestination = nil
        planResult = nil
        errorMessage = nil
    }

    func calculatePlan(originWeather: Weather?) async {
        planGeneration += 1
        let generation = planGeneration

        guard let destination = selectedDestination,
              let destLat = destination.latitude,
              let destLon = destination.longitude else {
            errorMessage = "Choose a city with valid coordinates to plan your commute."
            planResult = nil
            isLoading = false
            return
        }

        let originCoord = coordinateProvider() ?? Self.fallbackCoordinate
        let destCoord = CLLocationCoordinate2D(latitude: destLat, longitude: destLon)

        isLoading = true
        errorMessage = nil

        do {
            let route = try await routeProvider.calculateRoute(from: originCoord, to: destCoord)
            guard !Task.isCancelled, self.planGeneration == generation else { return }

            let samples = CommutePlanner.sampleRoute(
                route: route.coordinates,
                travelTime: route.expectedTravelTime,
                departure: departureDate,
                count: 4
            )
            let hourlyBySample = await resolveHourlyForecastsAlongRoute(
                samples: samples,
                destination: destination,
                fallbackWeather: originWeather
            )
            guard !Task.isCancelled, self.planGeneration == generation else { return }

            guard let summary = CommuteWeatherEvaluator.evaluate(samples: samples, hourlyForecastsBySample: hourlyBySample) else {
                errorMessage = "Hourly forecast data is unavailable for this route."
                planResult = nil
                isLoading = false
                return
            }

            planResult = CommutePlanResult(
                destinationName: destination.cityName,
                travelTime: route.expectedTravelTime,
                distance: route.distance,
                routeName: route.name,
                summary: summary
            )
        } catch {
            guard !Task.isCancelled, self.planGeneration == generation else { return }
            logger.error("Failed to calculate commute plan: \(error.localizedDescription)")
            errorMessage = error.localizedDescription
            planResult = nil
        }

        if self.planGeneration == generation {
            isLoading = false
        }
    }

    private func resolveHourlyForecastsAlongRoute(
        samples: [CommuteSample],
        destination: SavedLocation,
        fallbackWeather: Weather?
    ) async -> [[HourlyWeather]] {
        let originHourly = fallbackWeather?.hourlyForecast ?? []
        var fetchedByIndex: [Int: [HourlyWeather]] = [:]

        await withTaskGroup(of: (Int, [HourlyWeather]).self) { group in
            for (index, sample) in samples.enumerated() {
                if index == 0, !originHourly.isEmpty {
                    fetchedByIndex[0] = originHourly
                    continue
                }
                let cityLabel = index == samples.count - 1
                    ? destination.cityName
                    : "\(destination.cityName) Route"
                let coord = CLLocation(latitude: sample.coordinate.latitude, longitude: sample.coordinate.longitude)
                group.addTask { [getWeatherUseCase] in
                    do {
                        let weather = try await getWeatherUseCase.execute(
                            for: coord,
                            cityName: cityLabel,
                            subtitle: destination.regionName,
                            locationStatus: .savedCity
                        )
                        return (index, weather.hourlyForecast)
                    } catch {
                        return (index, [])
                    }
                }
            }
            for await (index, hourly) in group where !hourly.isEmpty {
                fetchedByIndex[index] = hourly
            }
        }

        let destinationFallback = fetchedByIndex[samples.count - 1] ?? originHourly
        return samples.indices.map { index in
            if let direct = fetchedByIndex[index], !direct.isEmpty {
                return direct
            }
            return destinationFallback
        }
    }
}
