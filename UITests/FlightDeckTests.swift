import XCTest

final class FlightDeckTests:XCTestCase {
    @MainActor
    func testFlightDeckAndCaptureScreens() throws {
        continueAfterFailure=false
        let app=XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments=["-isolated-ui-test","-new-station","-fx.reduced","YES","-fx.sound","NO","-AppleLanguages","(en)"]
        app.launch()
        func tap(_ text:String,file:StaticString=#filePath,line:UInt=#line) {
            let b=app.buttons[text].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout:8),"Missing "+text,file:file,line:line)
            b.tap()
        }
        func shot(_ name:String) {
            let attachment=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            attachment.name=name;attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTAssertTrue(app.buttons["begin"].waitForExistence(timeout:10))
        shot("01-command")
        tap("Station");XCTAssertTrue(app.buttons["Emergency Power"].waitForExistence(timeout:6));shot("02-station-atlas")
        tap("Emergency Power");XCTAssertTrue(app.buttons["First Light"].waitForExistence(timeout:6));shot("03-mission-manifest")
        tap("First Light");tap("tile-9")
        let available=expectation(for:NSPredicate(format:"isEnabled == true"),evaluatedWith:app.buttons["Undo"])
        wait(for:[available],timeout:6)
        tap("Undo");tap("Redo")
        tap("Pause");tap("Resume circuit")
        app.terminate()
        app.launchArguments.removeAll{$0=="-new-station"};app.launch()
        XCTAssertTrue(app.buttons["tile-2"].waitForExistence(timeout:8));shot("04-live-circuit")
        tap("tile-2");XCTAssertTrue(app.buttons["Next circuit"].waitForExistence(timeout:8));shot("05-restoration")
        tap("Deck manifest");tap("Back");tap("Manual")
        XCTAssertTrue(app.buttons["Browse all components"].waitForExistence(timeout:8));shot("06-field-manual")
        tap("Engineer");XCTAssertTrue(app.buttons["Edit engineer ID"].waitForExistence(timeout:8));shot("07-engineer-id")
        tap("Command");tap("Game modes");XCTAssertTrue(app.buttons["Endless"].waitForExistence(timeout:8));shot("08-game-modes")
        tap("Endless");XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout:10));tap("Hint")
        XCTAssertTrue(app.staticTexts["RESTORATION HINT"].waitForExistence(timeout:6))
    }
    @MainActor
    func testEngineerNameAndSettings() {
        let app=XCUIApplication()
        app.launchArguments=["-isolated-ui-test","-new-station","-AppleLanguages","(en)"]
        app.launch()
        let settings=app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout:10))
        settings.tap()
        let haptics=app.switches["Haptic feedback"].firstMatch
        XCTAssertTrue(haptics.waitForExistence(timeout:8))
        let original=haptics.value as? String
        haptics.tap()
        XCTAssertNotEqual(haptics.value as? String,original)
        haptics.tap()
        app.buttons["Back"].firstMatch.tap()
        app.buttons["Engineer"].tap()
        app.buttons["Edit engineer ID"].tap()
        let name=app.textFields["Field Engineer"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout:8))
        app.buttons["Clear callsign"].tap()
        name.typeText("Mira\n")
        app.buttons["Save ID"].tap()
        XCTAssertTrue(app.staticTexts["Mira"].waitForExistence(timeout:8))
        app.terminate()
        app.launchArguments.removeAll{$0=="-new-station"}
        app.launch()
        app.buttons["Engineer"].tap()
        XCTAssertTrue(app.staticTexts["Mira"].waitForExistence(timeout:8))
    }
}

extension FlightDeckTests {
    @MainActor
    func testPrivacyButtonAndBrowserFallbackResumeCircuit() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let device = XCUIDevice.shared
        device.orientation = .portrait
        defer { device.orientation = .portrait }
        func expectOrientation(landscape: Bool, line: UInt = #line) {
            let orientation = NSPredicate { _, _ in
                let frame = app.windows.firstMatch.frame
                return !frame.isEmpty && (frame.width > frame.height) == landscape
            }
            let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: orientation, object: nil)], timeout: 10)
            XCTAssertEqual(result, .completed, line: line)
        }
        app.launchArguments = ["-isolated-ui-test", "-new-station"]
        app.launch()
        let policy = app.buttons["Privacy Policy"]
        XCTAssertTrue(policy.waitForExistence(timeout: 10))
        XCTAssertTrue(policy.isHittable)
        XCTAssertGreaterThanOrEqual(policy.frame.height, 44)
        policy.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 8))
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            device.orientation = orientation
            expectOrientation(landscape: true)
            let page = app.webViews.firstMatch.frame
            let screen = app.windows.firstMatch.frame
            XCTAssertEqual(page.width, screen.width, accuracy: 1)
            XCTAssertEqual(page.height, screen.height, accuracy: 1)
            XCTAssertTrue(done.isHittable)
        }
        done.tap()
        expectOrientation(landscape: false)
        XCTAssertTrue(policy.isHittable)

        app.buttons["Station"].tap()
        app.buttons["Emergency Power"].tap()
        app.buttons["First Light"].tap()
        XCTAssertTrue(app.buttons["tile-2"].waitForExistence(timeout: 8))
        app.terminate()
        app.launchArguments = ["-isolated-ui-test"]
        app.launchEnvironment["TEST_ENTRY_ADDRESS"] = "https://127.0.0.1:65534/"
        app.launch()
        let retry = app.buttons["Retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 60))
        device.orientation = .landscapeRight
        expectOrientation(landscape: true)
        retry.tap()
        let game = app.buttons["Open game"]
        XCTAssertTrue(game.waitForExistence(timeout: 60))
        game.tap()
        expectOrientation(landscape: false)
        device.orientation = .landscapeLeft
        expectOrientation(landscape: false)
        XCTAssertTrue(app.buttons["tile-2"].waitForExistence(timeout: 8))
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "TEST_ENTRY_ADDRESS")
        app.launch()
        XCTAssertTrue(retry.waitForExistence(timeout: 60))
    }
}
