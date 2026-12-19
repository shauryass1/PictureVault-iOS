






import XCTest

final class PictureVaultUITests: XCTestCase {

    override func setUpWithError() throws {



        continueAfterFailure = false


    }

    override func tearDownWithError() throws {

    }

    @MainActor
    func testLaunchShowsGalleryAndImportEntryPoint() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["Gallery"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Import Photos"].exists)
    }

    @MainActor
    func testLaunchPerformance() throws {

        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
