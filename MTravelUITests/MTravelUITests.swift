import XCTest

final class MTravelUITests: XCTestCase {
    @MainActor
    func testCreateGroupAndSaveRide() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uitest"]
        app.launch()

        app.buttons["Utwórz grupę"].tap()
        let name = app.textFields["Np. Dojazdy do pracy"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Dojazdy do pracy")

        let newMember = app.textFields["Dodaj osobę"]
        newMember.tap()
        for person in ["Ania", "Bartek", "Celina"] {
            newMember.typeText(person)
            app.buttons["Dodaj"].tap()
        }
        takeScreenshot("1-grupa")
        app.buttons["Zapisz"].tap()

        let nextDriver = app.staticTexts["nextDriver"]
        XCTAssertTrue(nextDriver.waitForExistence(timeout: 10))
        XCTAssertEqual(nextDriver.label, "Ania")

        app.buttons["Zapisz przejazd"].tap()
        XCTAssertTrue(app.navigationBars["Nowy przejazd"].waitForExistence(timeout: 10))
        takeScreenshot("2-przejazd")
        app.buttons["Zapisz"].tap()

        let bartekIsNext = expectation(for: NSPredicate(format: "label == 'Bartek'"), evaluatedWith: nextDriver)
        wait(for: [bartekIsNext], timeout: 10)
        XCTAssertTrue(app.navigationBars["Nowy przejazd"].waitForNonExistence(timeout: 10))
        takeScreenshot("3-kolejka")

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Historia"].waitForExistence(timeout: 10))
        takeScreenshot("4-bilans")
    }

    @MainActor
    private func takeScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
