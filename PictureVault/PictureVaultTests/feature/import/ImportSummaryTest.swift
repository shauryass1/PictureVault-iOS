
import XCTest
@testable import PictureVault

final class ImportSummaryTests: XCTestCase {

    func testSuccessfulImportCount() {

        let results = [
            PhotoImportResult(
                id: UUID(),
                filename: "photo1.jpg",
                status: .imported
            ),
            PhotoImportResult(
                id: UUID(),
                filename: "photo2.jpg",
                status: .imported
            )
        ]

        let summary = ImportSummary(results: results)

        XCTAssertEqual(summary.importedCount, 2)
        XCTAssertEqual(summary.alreadyPresentCount, 0)
        XCTAssertEqual(summary.failedCount, 0)
        XCTAssertEqual(summary.totalCount, 2)
    }

    func testDuplicateCount() {

        let results = [
            PhotoImportResult(
                id: UUID(),
                filename: "photo1.jpg",
                status: .alreadyPresent
            )
        ]

        let summary = ImportSummary(results: results)

        XCTAssertEqual(summary.alreadyPresentCount, 1)
        XCTAssertEqual(summary.importedCount, 0)
    }

    func testFailureCount() {

        let results = [
            PhotoImportResult(
                id: UUID(),
                filename: "photo1.jpg",
                status: .failed("Import failed")
            )
        ]

        let summary = ImportSummary(results: results)

        XCTAssertEqual(summary.failedCount, 1)
    }

    func testMixedImportResults() {

        let results = [
            PhotoImportResult(
                id: UUID(),
                filename: "one.jpg",
                status: .imported
            ),
            PhotoImportResult(
                id: UUID(),
                filename: "two.jpg",
                status: .alreadyPresent
            ),
            PhotoImportResult(
                id: UUID(),
                filename: "three.jpg",
                status: .failed("Invalid file")
            )
        ]

        let summary = ImportSummary(results: results)

        XCTAssertEqual(summary.importedCount, 1)
        XCTAssertEqual(summary.alreadyPresentCount, 1)
        XCTAssertEqual(summary.failedCount, 1)
        XCTAssertEqual(summary.totalCount, 3)
    }

    func testEmptySummary() {

        let summary = ImportSummary(results: [])

        XCTAssertEqual(summary.importedCount, 0)
        XCTAssertEqual(summary.alreadyPresentCount, 0)
        XCTAssertEqual(summary.failedCount, 0)
        XCTAssertEqual(summary.totalCount, 0)
    }
}
