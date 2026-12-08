import XCTest

final class PaceUITests: XCTestCase {
    func testLaunchPerformance() {
        let options = XCTMeasureOptions()
        options.iterationCount = 10
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) {
            let app = XCUIApplication()
            app.launch()
        }
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    func testCaptureScreenshots() {
        let app = XCUIApplication(); app.launchArguments = ["-ui-testing-reset"]; app.launch()
        capture("01-onboarding")
        app.buttons["exploreSample"].tap()
        XCTAssertTrue(app.otherElements["paceDial"].waitForExistence(timeout: 10))
        capture("02-dashboard")
        app.buttons["planPurchase"].tap()
        XCTAssertTrue(app.textFields["simulationAmount"].waitForExistence(timeout: 5))
        app.buttons["samplePurchase5000"].tap()
        capture("03-purchase-ripple")
        app.buttons["Close"].tap()
        app.tabBars.buttons["River"].tap(); capture("04-cashflow-river")
        app.tabBars.buttons["Activity"].tap(); capture("05-transactions")
        app.tabBars.buttons["Insights"].tap(); capture("06-insights")
        app.terminate()
        app.launchArguments = ["-ui-testing-dark"]
        app.launch()
        if app.buttons["exploreSample"].exists { app.buttons["exploreSample"].tap() }
        XCTAssertTrue(app.otherElements["paceDial"].waitForExistence(timeout: 10))
        capture("07-dark-dashboard")
    }
    func testDashboardAndSimulationIsReadOnly() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-reset"]
        app.launch()
        if app.buttons["exploreSample"].exists { app.buttons["exploreSample"].tap() }
        XCTAssertTrue(app.otherElements["paceDial"].waitForExistence(timeout: 10))
        app.buttons["planPurchase"].tap()
        let amount = app.textFields["simulationAmount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap(); amount.typeText("5000")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.otherElements["paceDial"].exists)
    }

    func testAddTransactionAndNavigate() {
        let app = XCUIApplication(); app.launchArguments = ["-ui-testing-reset"]; app.launch()
        if app.buttons["exploreSample"].exists { app.buttons["exploreSample"].tap() }
        app.buttons["addTransactionFromDashboard"].tap()
        let title = app.textFields["transactionTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("UI test expense")
        let amount = app.textFields["transactionAmount"]
        amount.tap(); amount.typeText("25")
        app.buttons["saveTransaction"].tap()
        XCTAssertTrue(app.staticTexts["UI test expense"].waitForExistence(timeout: 5))
        app.tabBars.buttons["River"].tap()
        XCTAssertTrue(app.staticTexts["Cashflow river"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Insights"].tap()
        XCTAssertTrue(app.staticTexts["Spending terrain"].waitForExistence(timeout: 5))
    }

    func testInsightsCategoryDrilldown() {
        let app = XCUIApplication(); app.launchArguments = ["-ui-testing-reset"]; app.launch()
        app.buttons["exploreSample"].tap()
        app.tabBars.buttons["Insights"].tap()
        let category = app.buttons["categoryfood"]
        for _ in 0..<4 where !category.isHittable { app.swipeUp() }
        XCTAssertTrue(category.isHittable)
        category.tap()
        XCTAssertTrue(app.staticTexts["FOOD DETAILS"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Groceries"].exists)
    }

    func testCommitmentAndAppearance() {
        let app = XCUIApplication(); app.launchArguments = ["-ui-testing-reset"]; app.launch()
        app.buttons["exploreSample"].tap()
        app.tabBars.buttons["River"].tap()
        app.buttons["manageCommitments"].tap()
        app.buttons["addCommitment"].tap()
        let title = app.textFields["commitmentTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Test insurance")
        let amount = app.textFields["commitmentAmount"]
        amount.tap(); amount.typeText("500")
        app.buttons["saveCommitment"].tap()
        XCTAssertTrue(app.staticTexts["Test insurance"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
    }
}
