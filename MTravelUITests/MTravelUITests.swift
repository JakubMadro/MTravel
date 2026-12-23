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
        require(groupName, in: app, timeout: 10)
        groupName.tap()
        groupName.typeText("Dojazdy do pracy")
        let newMember = app.textFields["Dodaj osobę"]
        let add = app.buttons["Dodaj"]
        for person in ["Bartek", "Celina"] {
            newMember.tap()
            newMember.typeText(person)
            let canAdd = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: add)
            wait(for: [canAdd], timeout: 10)
            add.tap()
        }
        takeScreenshot("2-nowa-grupa")
        app.buttons["Zapisz"].tap()

        waitForNextDriver(app, "Ania (Ty)")
        app.buttons["Zapisz przejazd"].tap()
        require(app.navigationBars["Nowy przejazd"], in: app, timeout: 10)
        takeScreenshot("3-przejazd")
        app.buttons["Zapisz"].tap()
        waitForNextDriver(app, "Bartek")
        XCTAssertTrue(app.navigationBars["Nowy przejazd"].waitForNonExistence(timeout: 10))
        takeScreenshot("4-kolejka")

        app.buttons["Zaproś"].tap()
        let codeLabel = app.descendants(matching: .any)["inviteCode"].firstMatch
        require(codeLabel, in: app, timeout: 10)
        let code = codeLabel.label
        takeScreenshot("5-zaproszenie")
        app.buttons["Gotowe"].tap()
        XCTAssertTrue(codeLabel.waitForNonExistence(timeout: 10))

        // Pierwszy przycisk na pasku to powrót do listy grup.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        require(app.buttons["Konto"], in: app, timeout: 10)
        app.buttons["Konto"].tap()
        require(app.buttons["Wyloguj się"], in: app, timeout: 10)
        app.buttons["Wyloguj się"].tap()

        signUp(app, name: "Bartek")
        app.buttons["Mam kod zaproszenia"].tap()
        let codeField = app.textFields["Kod zaproszenia"]
        require(codeField, in: app, timeout: 10)
        codeField.tap()
        codeField.typeText(code)
        app.buttons["Dołącz"].tap()

        let itsMe = app.buttons["To ja: Bartek"]
        require(itsMe, in: app, timeout: 20)
        takeScreenshot("6-kim-jestes")
        itsMe.tap()
        waitForNextDriver(app, "Bartek (Ty)")

        for _ in 0..<3 where !app.staticTexts["Historia"].exists { app.swipeUp() }
        require(app.staticTexts["Historia"], in: app, timeout: 10)
        takeScreenshot("7-bilans")
    }

    @MainActor
    private func signUp(_ app: XCUIApplication, name: String) {
        let newAccount = app.buttons["Nowe konto"]
        require(newAccount, in: app, timeout: 30)
        newAccount.tap()
        let fields = [
            (app.textFields["Imię"], name),
            (app.textFields["E-mail"], "\(name.lowercased())-\(UUID().uuidString.prefix(8))@example.com"),
            (app.secureTextFields["Hasło"], "haslo-testowe"),
        ]
        for (field, text) in fields {
            require(field, in: app, timeout: 10)
            field.tap()
            field.typeText(text)
        }
        takeScreenshot("1-konto-\(name)")
        app.buttons["Załóż konto"].tap()

        // System może zaproponować zapisanie hasła.
        let notNow = app.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 5) { notNow.tap() }
        require(app.buttons["Mam kod zaproszenia"], in: app, timeout: 20)
    }

    @MainActor
    private func waitForNextDriver(_ app: XCUIApplication, _ name: String) {
        let isNext = expectation(
            for: NSPredicate(format: "exists == true AND label == %@", name),
            evaluatedWith: app.staticTexts["nextDriver"])
        wait(for: [isNext], timeout: 20)
    }

    /// Przy błędzie wypisuje zawartość ekranu, żeby przyczynę było widać w logu.
    @MainActor
    private func require(
        _ element: XCUIElement, in app: XCUIApplication, timeout: TimeInterval,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard !element.waitForExistence(timeout: timeout) else { return }
        takeScreenshot("blad")
        let screen = [app, XCUIApplication(bundleIdentifier: "com.apple.springboard")].map { source in
            source.debugDescription
                .components(separatedBy: "\n")
                .filter { $0.contains("label:") || $0.contains("Sheet") || $0.contains("Alert") }
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .joined(separator: " | ")
        }
        XCTFail("Brak elementu \(element). Aplikacja: \(screen[0]) System: \(screen[1])", file: file, line: line)
    }

    @MainActor
    private func takeScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
