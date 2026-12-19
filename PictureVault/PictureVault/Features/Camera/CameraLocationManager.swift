import Foundation
import Combine
import CoreLocation

struct PhotoLocation: Codable, Equatable {
    let latitude: Double
    let longitude: Double
}

enum CameraLocationError: LocalizedError {
    case permissionDenied
    case locationUnavailable

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Location permission was not granted."
        case .locationUnavailable:
            return "Unable to obtain your current location."
        }
    }
}

@MainActor
final class CameraLocationManager: NSObject, ObservableObject {
    let objectWillChange = ObservableObjectPublisher()


    @Published private(set) var authorizationStatus:
        CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()

    private var authorizationContinuation:
        CheckedContinuation<Bool, Never>?

    private var locationContinuation:
        CheckedContinuation<PhotoLocation, Error>?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }



    func requestCurrentLocation() async throws -> PhotoLocation {

        guard CLLocationManager.locationServicesEnabled() else {
            throw CameraLocationError.locationUnavailable
        }

        var status = manager.authorizationStatus

        if status == .notDetermined {

            let granted = await requestLocationPermission()

            guard granted else {
                throw CameraLocationError.permissionDenied
            }

            status = manager.authorizationStatus
        }

        guard status == .authorizedWhenInUse ||
              status == .authorizedAlways else {
            throw CameraLocationError.permissionDenied
        }

        guard !Task.isCancelled else {
            throw CameraLocationError.locationUnavailable
        }

        return try await withCheckedThrowingContinuation {
            continuation in

            locationContinuation = continuation
            manager.requestLocation()
        }
    }



    private func requestLocationPermission() async -> Bool {

        await withCheckedContinuation { continuation in

            authorizationContinuation = continuation

            manager.requestWhenInUseAuthorization()
        }
    }



    func cancelPendingLocationRequest() {
        manager.stopUpdatingLocation()

        if let continuation = authorizationContinuation {
            authorizationContinuation = nil
            continuation.resume(returning: false)
        }

        if let continuation = locationContinuation {
            locationContinuation = nil
            continuation.resume(throwing: CameraLocationError.locationUnavailable)
        }
    }
}



extension CameraLocationManager: CLLocationManagerDelegate {

    func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager
    ) {

        authorizationStatus = manager.authorizationStatus

        guard let continuation = authorizationContinuation else {
            return
        }

        switch manager.authorizationStatus {

        case .authorizedAlways, .authorizedWhenInUse:
            authorizationContinuation = nil
            continuation.resume(returning: true)

        case .denied, .restricted:
            authorizationContinuation = nil
            continuation.resume(returning: false)

        case .notDetermined:
            break

        @unknown default:
            authorizationContinuation = nil
            continuation.resume(returning: false)
        }
    }

    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {

        guard let location = locations.last else {
            return
        }

        if let continuation = locationContinuation {
            locationContinuation = nil
            continuation.resume(
                returning: PhotoLocation(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude
                )
            )
        }
    }

    func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {

        if let continuation = locationContinuation {
            locationContinuation = nil
            continuation.resume(throwing: error)
        }
    }
}
