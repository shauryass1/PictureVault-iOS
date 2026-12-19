
import XCTest
import AVFoundation
@testable import PictureVault

@MainActor
final class CameraPermissionManagerTests: XCTestCase {

    func testPermissionManagerInitializes() {

        let manager = CameraPermissionManager()

        XCTAssertNotNil(manager)
    }

    func testAuthorizedCameraPermissionIsRecognized() async throws{

        let status = AVCaptureDevice.authorizationStatus(
            for: .video
        )

        guard status == .authorized else {
            throw XCTSkip(
                "Grant camera permission in Settings to run this test."
            )
        }

        let manager = CameraPermissionManager()

        let result = await manager.requestPermission()

        if case .granted = result {
            XCTAssertTrue(manager.isAuthorized)
            XCTAssertFalse(manager.isDenied)
        } else {
            XCTFail("Expected camera permission to be granted")
        }
    }

    func testDeniedPermissionIsRecognized() async throws{

        let status = AVCaptureDevice.authorizationStatus(
            for: .video
        )

        guard status == .denied || status == .restricted else {
            throw XCTSkip(
                "Camera permission must be denied to run this test."
            )
        }

        let manager = CameraPermissionManager()

        let result = await manager.requestPermission()

        if case .denied = result {
            XCTAssertFalse(manager.isAuthorized)
            XCTAssertTrue(manager.isDenied)
        } else {
            XCTFail("Expected camera permission to be denied")
        }
    }
}
