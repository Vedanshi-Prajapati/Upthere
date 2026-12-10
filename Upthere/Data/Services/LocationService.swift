import Foundation
import CoreLocation
import Observation
import os

@Observable
@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    static let shared = LocationService()

    // Explicit Default Fallback Location: Ghaziabad, Uttar Pradesh, India
    static let fallbackCoordinate = CLLocation(latitude: 28.6692, longitude: 77.4538)
    static let fallbackCityName = "Ghaziabad"
    static let fallbackRegionName = "Uttar Pradesh, India"

    private(set) var authorizationStatus: CLAuthorizationStatus
    private(set) var accuracyAuthorization: CLAccuracyAuthorization
    private(set) var isLocationServicesEnabled: Bool
    private(set) var currentLocation: CLLocation?
    private(set) var currentCityName: String = fallbackCityName
    private(set) var currentSubtitle: String = ""
    private(set) var currentStatus: LocationStatus = .live
    @ObservationIgnored var onCityResolved: (@MainActor (String) -> Void)?

    @ObservationIgnored private var streamContinuations: [UUID: AsyncStream<CLLocation>.Continuation] = [:]

    var locationUpdates: AsyncStream<CLLocation> {
        AsyncStream { continuation in
            let id = UUID()
            self.streamContinuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.streamContinuations.removeValue(forKey: id)
                }
            }
        }
    }

    private let clManager: any LocationManagerProtocol
    private let isLocationServicesEnabledProvider: (@Sendable () -> Bool)?
    let timeoutSleep: @Sendable (Duration) async throws -> Void
    private let requestTimeout: Duration
    let geocodeTimeout: Duration
    let geocoder: any GeocoderProtocol
    let savedLocationsProvider: (@Sendable () -> [SavedLocation])?
    @ObservationIgnored private var locationContinuations: [(id: UUID, continuation: CheckedContinuation<CLLocation, Error>)] = []
    @ObservationIgnored private var authContinuations: [(id: UUID, continuation: CheckedContinuation<CLAuthorizationStatus, Never>)] = []
    @ObservationIgnored private var requestGeneration: Int = 0
    @ObservationIgnored private var timeoutTasks: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var geocodeTask: Task<Void, Never>?
    @ObservationIgnored var geocodeCache: [String: (cityName: String, subtitle: String)] = [:]

    convenience override init() {
        self.init(manager: CLLocationManager(), isLocationServicesEnabledProvider: nil)
    }

    init(
        manager: any LocationManagerProtocol,
        isLocationServicesEnabledProvider: (@Sendable () -> Bool)? = nil,
        timeoutSleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        requestTimeout: Duration = .seconds(3.5),
        geocodeTimeout: Duration = .seconds(5.0),
        geocoder: any GeocoderProtocol = SystemGeocoder(),
        savedLocationsProvider: (@Sendable () -> [SavedLocation])? = nil
    ) {
        self.clManager = manager
        self.isLocationServicesEnabledProvider = isLocationServicesEnabledProvider
        self.timeoutSleep = timeoutSleep
        self.requestTimeout = requestTimeout
        self.geocodeTimeout = geocodeTimeout
        self.geocoder = geocoder
        self.savedLocationsProvider = savedLocationsProvider
        self.authorizationStatus = manager.authorizationStatus
        self.accuracyAuthorization = manager.accuracyAuthorization
        self.isLocationServicesEnabled = true
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.distanceFilter = 1000 // 1 kilometer to prevent battery drain
    }

    func requestAuthorization() {
        if authorizationStatus == .notDetermined {
            clManager.requestWhenInUseAuthorization()
        }
    }

    var authorizationError: LocationServiceError {
        if !isLocationServicesEnabled {
            return .servicesDisabled
        }
        switch authorizationStatus {
        case .restricted:
            return .restricted
        case .denied, .notDetermined:
            return .permissionDenied
        default:
            return .permissionDenied
        }
    }

    var isAuthorized: Bool {
        #if os(iOS)
        return authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
        #else
        return authorizationStatus == .authorizedAlways
        #endif
    }

    var isReducedAccuracy: Bool {
        accuracyAuthorization == .reducedAccuracy
    }

    func requestCurrentLocation(force: Bool = false) async throws -> CLLocation {
        let servicesEnabled = await Task.detached(priority: .userInitiated) { [isLocationServicesEnabledProvider] in
            if let custom = isLocationServicesEnabledProvider {
                return custom()
            }
            return CLLocationManager.locationServicesEnabled()
        }.value
        self.isLocationServicesEnabled = servicesEnabled
        guard servicesEnabled else {
            self.currentStatus = .servicesDisabled
            throw LocationServiceError.servicesDisabled
        }

        if authorizationStatus == .denied {
            self.currentStatus = .denied
            throw LocationServiceError.permissionDenied
        }
        if authorizationStatus == .restricted {
            self.currentStatus = .restricted
            throw LocationServiceError.restricted
        }

        // Return recent valid cached location if fresh (< 30 seconds) and not forced
        if !force, let location = currentLocation,
           Date().timeIntervalSince(location.timestamp) < 30,
           isValidCoordinate(location.coordinate) {
            return location
        }

        // If authorization is not determined yet, wait for user response via locationManagerDidChangeAuthorization
        try await awaitAuthorizationIfNeeded()

        guard isAuthorized else {
            throw LocationServiceError.permissionDenied
        }

        requestGeneration += 1
        let generation = requestGeneration

        // Request timeout task tied to this request generation
        timeoutTasks[generation] = Task { [weak self, timeoutSleep, requestTimeout] in
            try? await timeoutSleep(requestTimeout)
            guard let self, !Task.isCancelled else { return }
            self.handleTimeout(for: generation)
        }

        let continuationId = UUID()
        let location: CLLocation = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CLLocation, Error>) in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                self.locationContinuations.append((id: continuationId, continuation: continuation))
                self.clManager.requestLocation()
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelLocationContinuation(id: continuationId)
            }
        }

        // Set initial city name without blocking the return of coordinates
        let initialFallback = matchSavedOrPresetCity(for: location) ?? "Current Location"
        self.currentCityName = initialFallback
        scheduleReverseGeocode(for: location)

        return location
    }

    func scheduleReverseGeocode(for location: CLLocation) {
        geocodeTask?.cancel()
        geocodeTask = Task { @MainActor [weak self] in
            guard let self, !Task.isCancelled else { return }
            let geo = await self.reverseGeocode(location: location)
            guard !Task.isCancelled else { return }
            self.updateCity(geo.cityName, subtitle: geo.subtitle)
        }
    }

    private func awaitAuthorizationIfNeeded() async throws {
        guard authorizationStatus == .notDetermined else { return }
        requestAuthorization()
        let authId = UUID()
        let timeoutTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled else { return }
            self?.cancelAuthContinuation(id: authId)
        }
        defer { timeoutTask.cancel() }

        let newStatus: CLAuthorizationStatus = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<CLAuthorizationStatus, Never>) in
                if Task.isCancelled {
                    continuation.resume(returning: authorizationStatus)
                    return
                }
                self.authContinuations.append((id: authId, continuation: continuation))
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelAuthContinuation(id: authId)
            }
        }
        try Task.checkCancellation()
        #if os(iOS)
        guard newStatus == .authorizedWhenInUse || newStatus == .authorizedAlways else {
            throw LocationServiceError.permissionDenied
        }
        #else
        guard newStatus == .authorizedAlways else {
            throw LocationServiceError.permissionDenied
        }
        #endif
    }

    private func cancelLocationContinuation(id: UUID) {
        guard let index = locationContinuations.firstIndex(where: { $0.id == id }) else { return }
        let entry = locationContinuations.remove(at: index)
        entry.continuation.resume(throwing: CancellationError())
    }

    private func cancelAuthContinuation(id: UUID) {
        guard let index = authContinuations.firstIndex(where: { $0.id == id }) else { return }
        let entry = authContinuations.remove(at: index)
        entry.continuation.resume(returning: authorizationStatus)
    }

    private func handleTimeout(for generation: Int) {
        timeoutTasks.removeValue(forKey: generation)
        guard self.requestGeneration == generation else {
            // Newer request already in flight or already resolved
            return
        }
        self.currentStatus = .timedOut
        resumeContinuations(with: .failure(LocationServiceError.timeout))
    }

    private func resumeContinuations(with result: Result<CLLocation, Error>) {
        guard !locationContinuations.isEmpty else { return }
        let continuations = self.locationContinuations
        self.locationContinuations.removeAll()
        timeoutTasks[requestGeneration]?.cancel()
        timeoutTasks.removeValue(forKey: requestGeneration)
        self.requestGeneration += 1
        for entry in continuations {
            entry.continuation.resume(with: result)
        }
    }

    func isValidCoordinate(_ coord: CLLocationCoordinate2D) -> Bool {
        guard coord.latitude.isFinite, coord.longitude.isFinite else { return false }
        guard coord.latitude >= -90.0, coord.latitude <= 90.0 else { return false }
        guard coord.longitude >= -180.0, coord.longitude <= 180.0 else { return false }
        return true
    }

    func updateCity(_ cityName: String, subtitle: String) {
        self.currentCityName = cityName
        self.currentSubtitle = subtitle
        self.onCityResolved?(cityName)
    }

    // MARK: - Lifecycle

    func pauseLocationUpdates() {
        clManager.stopUpdatingLocation()
    }

    func resumeLocationUpdates() {
        if isAuthorized {
            clManager.startUpdatingLocation()
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        self.authorizationStatus = manager.authorizationStatus
        self.accuracyAuthorization = manager.accuracyAuthorization

        let callbacks = self.authContinuations
        self.authContinuations.removeAll()
        for entry in callbacks {
            entry.continuation.resume(returning: manager.authorizationStatus)
        }

        if isAuthorized && callbacks.isEmpty && !locationContinuations.isEmpty {
            clManager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        guard isValidCoordinate(location.coordinate) else {
            self.currentStatus = .unavailable
            resumeContinuations(with: .failure(LocationServiceError.invalidCoordinates))
            return
        }

        self.currentStatus = .live
        let previous = self.currentLocation
        self.currentLocation = location

        resumeContinuations(with: .success(location))

        let initialFallback = matchSavedOrPresetCity(for: location) ?? "Current Location"
        self.currentCityName = initialFallback
        scheduleReverseGeocode(for: location)

        let shouldNotify: Bool
        if let previous = previous {
            shouldNotify = location.distance(from: previous) > 500
        } else {
            shouldNotify = true
        }

        if shouldNotify {
            for continuation in streamContinuations.values {
                continuation.yield(location)
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let locError = error as? LocationServiceError {
            self.currentStatus = LocationStatus.from(locError)
        } else if let clError = error as? CLError, clError.code == .denied {
            self.currentStatus = .denied
        } else {
            self.currentStatus = .unavailable
        }
        resumeContinuations(with: .failure(error))
    }
}
