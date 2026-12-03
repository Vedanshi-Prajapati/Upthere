import CoreLocation
import Foundation
@preconcurrency import MapKit

enum LocationResolutionStatus: Equatable, Sendable {
    case liveGPS(CLLocation)
    case approximateGPS(CLLocation)
    case manualSelected(SavedLocation)
    case fallbackDefault(reason: String)
}

enum LocationServiceError: LocalizedError, Sendable {
    case servicesDisabled
    case permissionDenied
    case restricted
    case timeout
    case invalidCoordinates

    var errorDescription: String? {
        switch self {
        case .servicesDisabled:
            return "Location Services are disabled on this device."
        case .permissionDenied:
            return "Location permission was denied. You can enable it in iOS Settings."
        case .restricted:
            return "Location access is restricted on this device."
        case .timeout:
            return "Location request timed out. Using fallback location."
        case .invalidCoordinates:
            return "Received invalid GPS coordinates."
        }
    }
}

extension LocationStatus {
    static func from(_ error: LocationServiceError) -> LocationStatus {
        switch error {
        case .permissionDenied:
            return .denied
        case .restricted:
            return .restricted
        case .servicesDisabled:
            return .servicesDisabled
        case .timeout:
            return .timedOut
        case .invalidCoordinates:
            return .unavailable
        }
    }

    static func from(_ error: Error?) -> LocationStatus {
        guard let error = error else { return .live }
        if let locError = error as? LocationServiceError {
            return from(locError)
        }
        return .unavailable
    }
}

protocol LocationManagerProtocol: AnyObject {
    var delegate: CLLocationManagerDelegate? { get set }
    var desiredAccuracy: CLLocationAccuracy { get set }
    var distanceFilter: CLLocationDistance { get set }
    var authorizationStatus: CLAuthorizationStatus { get }
    var accuracyAuthorization: CLAccuracyAuthorization { get }
    func requestWhenInUseAuthorization()
    func requestLocation()
    func startUpdatingLocation()
    func stopUpdatingLocation()
}

extension CLLocationManager: LocationManagerProtocol {}

protocol GeocoderProtocol: Sendable {
    func reverseGeocode(location: CLLocation) async throws -> String?
}

final class SystemGeocoder: GeocoderProtocol {
    func reverseGeocode(location: CLLocation) async throws -> String? {
        guard let request = MKReverseGeocodingRequest(location: location) else { return nil }
        let mapItems = try await request.mapItems
        // Convert MKReverseGeocodingRequest results to a plain Sendable struct inside callback before returning
        let firstItem: MapItemData? = mapItems.first.map { item in
            MapItemData(
                name: item.name,
                locality: item.addressRepresentations?.cityName,
                region: item.addressRepresentations?.regionName,
                coordinate: item.location.coordinate
            )
        }
        return firstItem?.locality ?? firstItem?.name
    }
}

