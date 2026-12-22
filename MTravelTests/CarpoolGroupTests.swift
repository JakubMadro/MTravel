import XCTest
@testable import MTravel

final class CarpoolGroupTests: XCTestCase {
    private let ania = Member(name: "Ania")
    private let bartek = Member(name: "Bartek")
    private let celina = Member(name: "Celina")

    private var everyone: Set<UUID> { [ania.id, bartek.id, celina.id] }

    private func makeGroup(_ rides: [Ride] = []) -> CarpoolGroup {
        CarpoolGroup(name: "Praca", members: [ania, bartek, celina], rides: rides)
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
            group.save(Ride(date: Date(timeIntervalSince1970: Double(day) * 86_400), driverID: driver.id,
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

    func testSavingExistingRideReplacesIt() {
        var edited = ride(1, ania, bartek)
        var group = makeGroup([edited])
        edited.driverID = bartek.id
        edited.passengerIDs = [ania.id]
        group.save(edited)
        XCTAssertEqual(group.rides, [edited])
        XCTAssertEqual(points(group), [-1, 1, 0])
        XCTAssertEqual(group.standings(excluding: edited.id).map(\.points), [0, 0, 0])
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
        XCTAssertNotNil(CarpoolGroup(name: "Praca", members: [ania]).validationMessage)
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
