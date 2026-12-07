import XCTest

/// Critical journeys, driven from seeded states (see docs/verification/state-map.md).
final class KoelifeUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ state: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-seed-state", state]
        app.launch()
        return app
    }

    /// The front door: tap-only picks, the Two Futures card, the soft ask, then the coach (spec 0003).
    @MainActor
    func testJumpReachesCoachInTaps() {
        let app = launch("reset.intro")
        app.buttons["jump.pick.ap.scroll"].tap()
        app.buttons["jump.next"].tap()
        XCTAssertTrue(app.buttons["jump.pick.w.make"].waitForExistence(timeout: 3))
        app.buttons["jump.pick.w.make"].tap()
        app.buttons["jump.next"].tap()
        XCTAssertTrue(app.buttons["jump.next"].waitForExistence(timeout: 3))
        app.buttons["jump.next"].tap() // first suggested move is preselected
        XCTAssertTrue(app.buttons["jump.hold"].waitForExistence(timeout: 3))
        app.buttons["jump.hold"].tap()
        app.buttons["jump.notifications.later"].tap()
        XCTAssertTrue(app.textFields["coach.input"].waitForExistence(timeout: 3) || app.textViews["coach.input"].exists)
    }

    @MainActor
    func testGoDeeperOpensMorning() {
        let app = launch("coach.after-jump")
        let card = app.buttons["coach.deeper.card"]
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        card.tap()
        XCTAssertTrue(app.textViews["reset.answer"].waitForExistence(timeout: 10) || app.textFields["reset.answer"].exists)
        app.buttons["reset.later"].tap()
        XCTAssertTrue(app.buttons["coach.deeper.card"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testEveningPlanFinishesIntoCoach() {
        let app = launch("reset.evening")
        app.buttons["evening.next"].tap()
        app.buttons["evening.next"].tap()
        app.buttons["plan.finish"].tap()
        XCTAssertTrue(app.textFields["coach.input"].waitForExistence(timeout: 3) || app.textViews["coach.input"].exists)
    }

    @MainActor
    func testCheckInDoneInThread() {
        let app = launch("coach.active")
        let done = app.buttons["checkin.done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 3))
        done.tap()
        XCTAssertTrue(app.staticTexts["You: Done"].waitForExistence(timeout: 3) || app.otherElements["You: Done"].exists)
    }

    @MainActor
    func testBrainDumpSortsIntoTodos() {
        let app = launch("coach.empty")
        let mic = app.buttons["coach.braindump"]
        XCTAssertTrue(mic.waitForExistence(timeout: 3))
        mic.tap()
        // The scripted engine speaks the sample dump; wait for its last sentence, then finish.
        let transcript = app.staticTexts["braindump.transcript"]
        XCTAssertTrue(transcript.waitForExistence(timeout: 5))
        let settled = NSPredicate(format: "label CONTAINS 'hate it'")
        expectation(for: settled, evaluatedWith: transcript)
        waitForExpectations(timeout: 10)
        app.buttons["braindump.done"].tap()
        XCTAssertTrue(app.buttons["tracking.undo"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testMapPathFromEmpty() {
        let app = launch("path.empty")
        app.tabBars.buttons["Two Futures"].tap()
        let map = app.buttons["path.map"]
        XCTAssertTrue(map.waitForExistence(timeout: 3))
        map.tap()
        app.buttons["path.draft"].tap()
        let save = app.buttons["path.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        // With a path, Two Futures draws old you vs new you above the path row.
        XCTAssertTrue(app.descendants(matching: .any)["futures.chart"].firstMatch.waitForExistence(timeout: 3))
        let open = app.buttons["path.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 3))
        if !open.isHittable {
            app.swipeUp()
        }
        open.tap()
        XCTAssertTrue(app.buttons["path.complete"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testAccessibilityAuditCoach() throws {
        let app = launch("coach.active")
        try app.performAccessibilityAudit(for: [.dynamicType, .sufficientElementDescription, .hitRegion]) { issue in
            // Name the element so a CI failure says what to fix.
            XCTFail("\(issue.compactDescription): \(issue.element?.debugDescription ?? "unknown element")")
            return true
        }
    }

    @MainActor
    func testLaunchPerformance() {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
