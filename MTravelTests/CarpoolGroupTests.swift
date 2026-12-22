import XCTest
@testable import MTravel

final class CarpoolGroupTests: XCTestCase {
    private let ania = Member(name: "Ania")
    private let bartek = Member(name: "Bartek")
    private let celina = Member(name: "Celina")

    private var everyone: Set<String> { [ania.id, bartek.id, celina.id] }

    private func makeGroup(_ rides: [Ride] = []) -> CarpoolGroup {
        CarpoolGroup(name: "Praca", ownerID: "konto-ani", userIDs: ["konto-ani"],
                     members: [ania, bartek, celina], rides: rides)
    }

    private func ride(_ day: Int, _ driver: Member, _ passengers: Member...) -> Ride {
        Ride(date: Date(timeIntervalSince1970: Double(day) * 86_400), driverID: driver.id,
             passengerIDs: Set(passengers.map(\.id)))
    }

    private func points(_ group: CarpoolGroup) -> [Int] { group.standings().map(\.points) }

    func testDriverGainsPointPerPassengerAndPassengersLoseOne() {
        let group = makeGroup([ride(1, ania, bartek, celina), ride(2, bartek, ania)])
        XCTAssertEqual(points(group), [1, 0, -1])
        XCTAssertEqual(group.standings().map(\.drives), [1, 1, 0])
    }

    func testEveryoneTakesTurnsWhenAllRideTogether() {
        var group = makeGroup()
        var drivers: [String] = []
        for day in 1...6 {
            let driver = group.suggestedDriver(among: everyone)!
            drivers.append(driver.name)
            group.rides.append(Ride(date: Date(timeIntervalSince1970: Double(day) * 86_400), driverID: driver.id,
                            passengerIDs: everyone.subtracting([driver.id])))
        }
        XCTAssertEqual(drivers, ["Ania", "Bartek", "Celina", "Ania", "Bartek", "Celina"])
        XCTAssertEqual(points(group), [0, 0, 0])
    }

    func testTieGoesToWhoeverDroveLongestAgo() {
        // Każda para się wyrównała, ale Bartek prowadził najdawniej.
        let group = makeGroup([ride(1, bartek, ania), ride(2, celina, bartek), ride(3, ania, celina)])
        XCTAssertEqual(points(group), [0, 0, 0])
        XCTAssertEqual(group.suggestedDriver(among: everyone), bartek)
    }

    func testAbsentPeopleAndNonDriversAreNotSuggested() {
        var group = makeGroup([ride(1, ania, bartek, celina)])
        XCTAssertEqual(group.suggestedDriver(among: [ania.id, celina.id]), celina)

        group.members[1].canDrive = false
        XCTAssertEqual(group.suggestedDriver(among: everyone), celina)
        XCTAssertNil(group.suggestedDriver(among: [bartek.id]))
    }

    func testEditedRideCanBeLeftOutOfSuggestion() {
        let edited = ride(1, ania, bartek)
        let group = makeGroup([edited])
        XCTAssertEqual(group.standings(excluding: edited.id).map(\.points), [0, 0, 0])
        XCTAssertEqual(group.suggestedDriver(among: [ania.id, bartek.id], excluding: edited.id), ania)
    }

    func testRemovingLinkedMemberRevokesAccessAndCode() {
        var group = makeGroup()
        group.members[0].userID = "konto-ani"
        group.members[1].userID = "konto-bartka"
        group.userIDs.append("konto-bartka")
        XCTAssertTrue(group.canRemove(group.members[1], asUser: "konto-ani"))
        XCTAssertFalse(group.canRemove(group.members[0], asUser: "konto-ani"))
        XCTAssertFalse(group.canRemove(group.members[0], asUser: "konto-bartka"))
        XCTAssertTrue(group.canRemove(group.members[2], asUser: "konto-bartka"))

        let oldCode = group.inviteCode
        group.removeMember(bartek.id)
        XCTAssertEqual(group.userIDs, ["konto-ani"])
        XCTAssertNotEqual(group.inviteCode, oldCode)
    }

    func testLeavingOwnerHandsGroupOver() {
        var group = makeGroup([ride(1, ania, bartek)])
        group.members[0].userID = "konto-ani"
        group.userIDs.append("konto-bartka")
        let code = group.inviteCode
        group.leave("konto-ani")
        XCTAssertEqual(group.ownerID, "konto-bartka")
        XCTAssertEqual(group.userIDs, ["konto-bartka"])
        XCTAssertEqual(group.inviteCode, code)
        XCTAssertEqual(group.members[0].isArchived, true)
        XCTAssertNil(group.members[0].userID)
        XCTAssertEqual(group.unassignedUserIDs, ["konto-bartka"])
    }

    func testInviteCode() {
        let code = InviteCode.random()
        XCTAssertEqual(code.count, InviteCode.length)
        XCTAssertEqual(InviteCode.normalized(" " + InviteCode.formatted(code).lowercased()), code)
    }

    func testUniqueName() {
        XCTAssertEqual(makeGroup().uniqueName("Darek"), "Darek")
        XCTAssertEqual(makeGroup().uniqueName("ania"), "ania 2")
    }

    func testRemovingMemberKeepsHistory() {
        var group = makeGroup([ride(1, ania, bartek)])
        group.removeMember(bartek.id)
        group.removeMember(celina.id)
        XCTAssertEqual(group.members.map(\.name), ["Ania", "Bartek"])
        XCTAssertEqual(group.activeMembers, [ania])
        XCTAssertEqual(points(group), [1, -1])
    }

    func testValidation() {
        XCTAssertNil(makeGroup().validationMessage)
        var group = makeGroup()
        group.name = " "
        XCTAssertNotNil(group.validationMessage)
        group = makeGroup()
        group.members[1].name = " ania"
        XCTAssertNotNil(group.validationMessage)
        group = makeGroup()
        group.members = [ania]
        XCTAssertNotNil(group.validationMessage)
        group = makeGroup()
        for index in group.members.indices { group.members[index].canDrive = false }
        XCTAssertNotNil(group.validationMessage)
    }

    func testPolishPlurals() {
        let expected = [0: "0 przejazdów", 1: "1 przejazd", 3: "3 przejazdy", 5: "5 przejazdów",
                        12: "12 przejazdów", 21: "21 przejazdów", 22: "22 przejazdy", 112: "112 przejazdów"]
        for (count, text) in expected { XCTAssertEqual(PolishText.rides(count), text) }
    }

    func testShareText() {
        XCTAssertEqual(makeGroup([ride(1, ania, bartek)]).shareText, """
        🚗 Praca
        Następny kierowca: Bartek

        Bilans:
        Ania: +1 (za kierownicą: 1)
        Celina: 0 (za kierownicą: 0)
        Bartek: −1 (za kierownicą: 0)
        """)
    }
}
