
import XCTest
import CoreLocation
@testable import PictureVault

@MainActor
final class CameraLocationManagerTests: XCTestCase {

    func testPhotoLocationStoresCoordinates() {

        let location = PhotoLocation(
            latitude: 37.7749,
            longitude: -122.4194
        )

        XCTAssertEqual(location.latitude, 37.7749)
        XCTAssertEqual(location.longitude, -122.4194)
    }

    func testPhotoLocationCanBeCompared() {

        let first = PhotoLocation(
            latitude: 40.7128,
            longitude: -74.0060
        )

        let second = PhotoLocation(
            latitude: 40.7128,
            longitude: -74.0060
        )

        XCTAssertEqual(first, second)
    }

    func testPhotoLocationCanBeEncoded() throws {

        let location = PhotoLocation(
            latitude: 48.8566,
            longitude: 2.3522
        )

        let data = try JSONEncoder().encode(location)

        let decoded = try JSONDecoder().decode(
            PhotoLocation.self,
            from: data
        )

        XCTAssertEqual(location, decoded)
    }

    func testLocationIsOptionalForPhotoImportRequest() {

        let request = PhotoImportRequest(
            sourceURL: URL(fileURLWithPath: "/tmp/camera.jpg"),
            sourceIdentifier: nil,
            originalFilename: "camera.jpg",
            sourceType: "camera",
            capturedAt: Date(),
            location: nil
        )

        XCTAssertNil(request.location)
        XCTAssertEqual(request.sourceType, "camera")
    }

    func testCameraRequestCanContainLocation() {

        let location = PhotoLocation(
            latitude: 51.5072,
            longitude: -0.1276
        )

        let request = PhotoImportRequest(
            sourceURL: URL(fileURLWithPath: "/tmp/camera.jpg"),
            sourceIdentifier: nil,
            originalFilename: "camera.jpg",
            sourceType: "camera",
            capturedAt: Date(),
            location: location
        )

        XCTAssertEqual(request.location, location)
    }

    func testPhotosImportRequestDoesNotContainCurrentLocation() {

        let request = PhotoImportRequest(
            sourceURL: URL(fileURLWithPath: "/tmp/photo.jpg"),
            sourceIdentifier: "photos-123",
            originalFilename: "photo.jpg",
            sourceType: "photos",
            capturedAt: nil,
            location: nil
        )

        XCTAssertEqual(request.sourceType, "photos")
        XCTAssertNil(request.location)
        XCTAssertNil(request.capturedAt)
    }
}
