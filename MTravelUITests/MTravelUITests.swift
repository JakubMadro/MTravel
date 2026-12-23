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
        tap(app.buttons["Utwórz grupę"], in: app)
        let groupName = app.textFields["Np. Dojazdy do pracy"]
        require(groupName, in: app, timeout: 90)
        type("Dojazdy do pracy", into: groupName, in: app)
        let newMember = app.textFields["Dodaj osobę"]
        let add = app.buttons["Dodaj"]
        for person in ["Bartek", "Celina"] {
            type(person, into: newMember, in: app)
            let canAdd = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: add)
            wait(for: [canAdd], timeout: 90)
            tap(add, in: app)
        }
        takeScreenshot("2-nowa-grupa")
        tap(app.buttons["Zapisz"], in: app)

        waitForNextDriver(app, "Ania (Ty)")
        tap(app.buttons["Zapisz przejazd"], in: app)
        require(app.navigationBars["Nowy przejazd"], in: app, timeout: 90)
        takeScreenshot("3-przejazd")
        tap(app.buttons["Zapisz"], in: app)
        waitForNextDriver(app, "Bartek")
        XCTAssertTrue(app.navigationBars["Nowy przejazd"].waitForNonExistence(timeout: 30))
        takeScreenshot("4-kolejka")

        tap(app.buttons["Zaproś"], in: app)
        let codeLabel = app.descendants(matching: .any)["inviteCode"].firstMatch
        require(codeLabel, in: app, timeout: 90)
        let code = codeLabel.label
        takeScreenshot("5-zaproszenie")
        tap(app.buttons["Gotowe"], in: app)
        XCTAssertTrue(codeLabel.waitForNonExistence(timeout: 30))

        // Pierwszy przycisk na pasku to powrót do listy grup.
        tap(app.navigationBars.buttons.element(boundBy: 0), in: app)
        require(app.buttons["Konto"], in: app, timeout: 90)
        tap(app.buttons["Konto"], in: app)
        require(app.buttons["Wyloguj się"], in: app, timeout: 90)
        tap(app.buttons["Wyloguj się"], in: app)

        signUp(app, name: "Bartek")
        tap(app.buttons["Mam kod zaproszenia"], in: app)
        let codeField = app.textFields["Kod zaproszenia"]
        require(codeField, in: app, timeout: 90)
        type(code, into: codeField, in: app)
        tap(app.buttons["Dołącz"], in: app)

        let itsMe = app.buttons["To ja: Bartek"]
        require(itsMe, in: app, timeout: 90)
        takeScreenshot("6-kim-jestes")
        tap(itsMe, in: app)
        waitForNextDriver(app, "Bartek (Ty)")

        for _ in 0..<3 where !app.staticTexts["Historia"].exists { app.swipeUp() }
        require(app.staticTexts["Historia"], in: app, timeout: 90)
        takeScreenshot("7-bilans")
    }

    @MainActor
    private func signUp(_ app: XCUIApplication, name: String) {
        let newAccount = app.buttons["Nowe konto"]
        require(newAccount, in: app, timeout: 90)
        tap(newAccount, in: app)
        let fields = [
            (app.textFields["Imię"], name),
            (app.textFields["E-mail"], "\(name.lowercased())-\(UUID().uuidString.prefix(8))@example.com"),
            (app.textFields["Hasło"], "haslo-testowe"),
        ]
        for (field, text) in fields {
            require(field, in: app, timeout: 90)
            type(text, into: field, in: app)
        }
        takeScreenshot("1-konto-\(name)")
        tap(app.buttons["Załóż konto"], in: app)
        require(app.buttons["Mam kod zaproszenia"], in: app, timeout: 90)
    }

    @MainActor
    private func waitForNextDriver(_ app: XCUIApplication, _ name: String) {
        let isNext = expectation(
            for: NSPredicate(format: "exists == true AND label == %@", name),
            evaluatedWith: app.staticTexts["nextDriver"])
        wait(for: [isNext], timeout: 90)
    }

    /// Przy błędzie wypisuje zawartość ekranu, żeby przyczynę było widać w logu.
    @MainActor
    private func require(
        _ element: XCUIElement, in app: XCUIApplication, timeout: TimeInterval,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard !element.waitForExistence(timeout: timeout) else { return }
        failWithScreen("Brak elementu \(element).", in: app, file: file, line: line)
    }

    @MainActor
    private func tap(
        _ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let isReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND isHittable == true"), object: element)
        guard XCTWaiter.wait(for: [isReady], timeout: 90) == .completed else {
            failWithScreen("Nie da się dotknąć: \(element).", in: app, file: file, line: line)
            return
        }
        element.tap()
    }

    /// Pisze dopiero, gdy pole ma kursor. Na wolnej maszynie klawiatura potrafi przejąć pierwsze dotknięcie.
    @MainActor
    private func type(
        _ text: String, into field: XCUIElement, in app: XCUIApplication,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        for _ in 0..<3 {
            tap(field, in: app, file: file, line: line)
            let isFocused = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
            if XCTWaiter.wait(for: [isFocused], timeout: 20) == .completed {
                field.typeText(text)
                return
            }
        }
        failWithScreen("Pole nie dostaje kursora: \(field).", in: app, file: file, line: line)
    }

    @MainActor
    private func failWithScreen(_ message: String, in app: XCUIApplication, file: StaticString, line: UInt) {
        takeScreenshot("blad")
        let screen = [app, XCUIApplication(bundleIdentifier: "com.apple.springboard")].map { source in
            source.debugDescription
                .components(separatedBy: "\n")
                .filter { $0.contains("label:") || $0.contains("Sheet") || $0.contains("Alert") }
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .joined(separator: " | ")
        }
        XCTFail("\(message) Aplikacja: \(screen[0]) System: \(screen[1])", file: file, line: line)
    }

    @MainActor
    private func takeScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
