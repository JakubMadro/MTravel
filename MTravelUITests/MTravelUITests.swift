import XCTest

/// Pełny przebieg na emulatorach Firebase: jedna osoba zakłada grupę i zapisuje przejazd,
/// a druga dołącza kodem i widzi tę samą kolejkę.
final class MTravelUITests: XCTestCase {
    @MainActor
    func testTwoPeopleShareGroup() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-emulator"]
        app.launch()

        signUp(app, name: "Ania")
        app.buttons["Utwórz grupę"].tap()
        let groupName = app.textFields["Np. Dojazdy do pracy"]
        XCTAssertTrue(groupName.waitForExistence(timeout: 10))
        groupName.tap()
        groupName.typeText("Dojazdy do pracy")
        let newMember = app.textFields["Dodaj osobę"]
        newMember.tap()
        for person in ["Bartek", "Celina"] {
            newMember.typeText(person)
            app.buttons["Dodaj"].tap()
        }
        takeScreenshot("2-nowa-grupa")
        app.buttons["Zapisz"].tap()

        waitForNextDriver(app, "Ania (Ty)")
        app.buttons["Zapisz przejazd"].tap()
        XCTAssertTrue(app.navigationBars["Nowy przejazd"].waitForExistence(timeout: 10))
        takeScreenshot("3-przejazd")
        app.buttons["Zapisz"].tap()
        waitForNextDriver(app, "Bartek")
        XCTAssertTrue(app.navigationBars["Nowy przejazd"].waitForNonExistence(timeout: 10))
        takeScreenshot("4-kolejka")

        app.buttons["Zaproś"].tap()
        let codeLabel = app.staticTexts["inviteCode"]
        XCTAssertTrue(codeLabel.waitForExistence(timeout: 10))
        let code = codeLabel.label
        takeScreenshot("5-zaproszenie")
        app.buttons["Gotowe"].tap()

        app.navigationBars.buttons["Przejazdy"].tap()
        app.buttons["Konto"].tap()
        app.buttons["Wyloguj się"].tap()

        signUp(app, name: "Bartek")
        app.buttons["Mam kod zaproszenia"].tap()
        let codeField = app.textFields["Kod zaproszenia"]
        XCTAssertTrue(codeField.waitForExistence(timeout: 10))
        codeField.tap()
        codeField.typeText(code)
        app.buttons["Dołącz"].tap()

        let itsMe = app.buttons["To ja: Bartek"]
        XCTAssertTrue(itsMe.waitForExistence(timeout: 20))
        takeScreenshot("6-kim-jestes")
        itsMe.tap()
        waitForNextDriver(app, "Bartek (Ty)")

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Historia"].waitForExistence(timeout: 10))
        takeScreenshot("7-bilans")
    }

    @MainActor
    private func signUp(_ app: XCUIApplication, name: String) {
        let newAccount = app.buttons["Nowe konto"]
        XCTAssertTrue(newAccount.waitForExistence(timeout: 30))
        newAccount.tap()
        let fields = [
            (app.textFields["Imię"], name),
            (app.textFields["E-mail"], "\(name.lowercased())-\(UUID().uuidString.prefix(8))@example.com"),
            (app.secureTextFields["Hasło"], "haslo-testowe"),
        ]
        for (field, text) in fields {
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tap()
            field.typeText(text)
        }
        takeScreenshot("1-konto-\(name)")
        app.buttons["Załóż konto"].tap()

        // System może zaproponować zapisanie hasła.
        let notNow = app.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 5) { notNow.tap() }
        XCTAssertTrue(app.buttons["Mam kod zaproszenia"].waitForExistence(timeout: 20))
    }

    @MainActor
    private func waitForNextDriver(_ app: XCUIApplication, _ name: String) {
        let isNext = expectation(
            for: NSPredicate(format: "exists == true AND label == %@", name),
            evaluatedWith: app.staticTexts["nextDriver"])
        wait(for: [isNext], timeout: 20)
    }

    @MainActor
    private func takeScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
