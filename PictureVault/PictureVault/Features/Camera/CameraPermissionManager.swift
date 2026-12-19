import Foundation
import AVFoundation
import UIKit
import Combine

@MainActor
final class CameraPermissionManager: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()

    @Published private(set) var isAuthorized = false
    @Published private(set) var isDenied = false

    init() {}

    enum PermissionResult {
        case granted
        case denied
    }



    func requestPermission() async -> PermissionResult {

        switch AVCaptureDevice.authorizationStatus(for: .video) {

        case .authorized:
            isAuthorized = true
            isDenied = false
            return .granted

        case .notDetermined:

            let granted = await AVCaptureDevice.requestAccess(
                for: .video
            )

            isAuthorized = granted
            isDenied = !granted

            return granted ? .granted : .denied

        case .denied, .restricted:

            isAuthorized = false
            isDenied = true

            return .denied

        @unknown default:

            isAuthorized = false
            isDenied = true

            return .denied
        }
    }



    func openSettings() {

        guard let settingsURL = URL(
            string: UIApplication.openSettingsURLString
        ) else {
            return
        }

        UIApplication.shared.open(settingsURL)
    }
}
