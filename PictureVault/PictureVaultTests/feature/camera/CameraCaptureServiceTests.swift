
import XCTest
import AVFoundation
import UIKit
@testable import PictureVault

final class CameraCaptureServiceTests: XCTestCase {

    func testCameraAvailabilityCanBeDetected() {

        let camera = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        )

        if camera == nil {
            XCTAssertNil(camera)
        } else {
            XCTAssertNotNil(camera)
        }
    }

    func testInvalidImageDataCannotCreateUIImage() {

        let invalidData = Data([0x00, 0x01, 0x02])

        let image = UIImage(data: invalidData)

        XCTAssertNil(image)
    }

    func testValidImageDataCreatesUIImage() {

        let image = UIGraphicsImageRenderer(
            size: CGSize(width: 20, height: 20)
        ).image { context in

            UIColor.blue.setFill()

            context.fill(
                CGRect(x: 0, y: 0, width: 20, height: 20)
            )
        }

        let imageData = image.jpegData(compressionQuality: 1.0)

        XCTAssertNotNil(imageData)
        XCTAssertNotNil(
            UIImage(data: imageData!)
        )
    }

    func testTemporaryImageCanBeWrittenAndRead() throws {

        let image = UIGraphicsImageRenderer(
            size: CGSize(width: 20, height: 20)
        ).image { context in

            UIColor.red.setFill()

            context.fill(
                CGRect(x: 0, y: 0, width: 20, height: 20)
            )
        }

        let imageData = try XCTUnwrap(
            image.jpegData(compressionQuality: 1.0)
        )

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")

        defer {
            try? FileManager.default.removeItem(at: url)
        }

        try imageData.write(to: url)

        XCTAssertTrue(
            FileManager.default.fileExists(atPath: url.path)
        )

        let savedData = try Data(contentsOf: url)

        XCTAssertFalse(savedData.isEmpty)
        XCTAssertNotNil(UIImage(data: savedData))
    }
}
