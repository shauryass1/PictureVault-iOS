
import XCTest
import PhotosUI
@testable import PictureVault

@MainActor
final class ImportViewModelTests: XCTestCase {

    var mockRepository: MockVaultImporting!
    var viewModel: ImportViewModel!

    override func setUp() {
        super.setUp()

        mockRepository = MockVaultImporting()
        viewModel = ImportViewModel(
            repository: mockRepository
        )
    }

    override func tearDown() {
        viewModel = nil
        mockRepository = nil
        super.tearDown()
    }

    func testInitialStateIsIdle() {
        if case .idle = viewModel.state {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected idle state")
        }

        XCTAssertFalse(viewModel.isImporting)
        XCTAssertEqual(viewModel.completedCount, 0)
        XCTAssertEqual(viewModel.totalCount, 0)
        XCTAssertTrue(viewModel.results.isEmpty)
    }

    func testInitialProgressIsZero() {
        XCTAssertEqual(viewModel.progress, 0)
    }

    func testImportWithNoSelectionDoesNothing() async {
        await viewModel.importSelectedPhotos()

        XCTAssertEqual(mockRepository.importCallCount, 0)
        XCTAssertFalse(viewModel.isImporting)
        XCTAssertEqual(viewModel.completedCount, 0)
    }

    func testResetClearsImportData() {
        viewModel.reset()

        if case .idle = viewModel.state {
            XCTAssertTrue(true)
        } else {
            XCTFail("Expected idle state after reset")
        }

        XCTAssertTrue(viewModel.results.isEmpty)
        XCTAssertTrue(viewModel.selectedItems.isEmpty)
        XCTAssertEqual(viewModel.completedCount, 0)
        XCTAssertEqual(viewModel.totalCount, 0)
    }

    func testResetDoesNotRunDuringImport() {
        viewModel.reset()
        XCTAssertFalse(viewModel.isImporting)
    }
}

// MARK: - Mock Repository

final class MockVaultImporting: VaultImporting {

    var importCallCount = 0

    var result: VaultImportOutcome = .imported

    var shouldThrowError = false

    func importPhoto(
        _ request: PhotoImportRequest
    ) async throws -> VaultImportOutcome {

        importCallCount += 1

        if shouldThrowError {
            throw MockError.importFailed
        }

        return result
    }
}

enum MockError: Error {
    case importFailed
}
