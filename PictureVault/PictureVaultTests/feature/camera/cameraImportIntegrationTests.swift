
import XCTest
@testable import PictureVault

@MainActor
final class CameraImportIntegrationTests: XCTestCase {

    func testCameraRequestUsesCameraSourceType() {

        let request = makeCameraRequest()

        XCTAssertEqual(request.sourceType, "camera")
        XCTAssertNil(request.sourceIdentifier)
        XCTAssertEqual(request.originalFilename, "capture.jpg")
    }

    func testCameraRequestHasCaptureDate() {

        let date = Date()

        let request = PhotoImportRequest(
            sourceURL: URL(fileURLWithPath: "/tmp/capture.jpg"),
            sourceIdentifier: nil,
            originalFilename: "capture.jpg",
            sourceType: "camera",
            capturedAt: date,
            location: nil
        )

        XCTAssertEqual(request.capturedAt, date)
    }

    func testRepositoryAcceptsCameraImport() async throws {

        let repository = MockCameraRepository(
            outcome: .imported
        )

        let request = makeCameraRequest()

        let result = try await repository.importPhoto(request)

        XCTAssertEqual(repository.importCallCount, 1)

        if case .imported = result {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected imported outcome")
        }
    }

    func testRepositoryDetectsDuplicateCameraImport() async throws {

        let repository = MockCameraRepository(
            outcome: .alreadyPresent
        )

        let result = try await repository.importPhoto(
            makeCameraRequest()
        )

        if case .alreadyPresent = result {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected already-present outcome")
        }
    }

    private func makeCameraRequest() -> PhotoImportRequest {

        PhotoImportRequest(
            sourceURL: URL(fileURLWithPath: "/tmp/capture.jpg"),
            sourceIdentifier: nil,
            originalFilename: "capture.jpg",
            sourceType: "camera",
            capturedAt: Date(),
            location: nil
        )
    }
}



@MainActor
final class MockCameraRepository: VaultImporting {

    let outcome: VaultImportOutcome

    private(set) var importCallCount = 0

    init(outcome: VaultImportOutcome) {
        self.outcome = outcome
    }

    func importPhoto(
        _ request: PhotoImportRequest
    ) async throws -> VaultImportOutcome {

        importCallCount += 1

        return outcome
    }
}
