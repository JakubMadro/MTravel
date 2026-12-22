import FirebaseFirestore
import XCTest
@testable import MTravel

final class FirestoreMappingTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeGroup() -> CarpoolGroup {
        CarpoolGroup(id: "g", name: "Praca", ownerID: "u1", userIDs: ["u1", "u2"], members: [
            Member(id: "z", name: "Ania", userID: "u1", addedAt: date),
            Member(id: "a", name: "Bartek", canDrive: false, isArchived: true, addedAt: date + 1),
        ])
    }

    func testGroupAndRideSurviveRoundTrip() {
        let group = makeGroup()
        XCTAssertEqual(CarpoolGroup(id: "g", data: group.firestoreData), group)

        let ride = Ride(id: "r", date: date, driverID: "z", passengerIDs: ["a"], note: "Korki")
        XCTAssertEqual(Ride(id: "r", data: ride.firestoreData), ride)
        XCTAssertNil(Ride(id: "r", data: ["note": "bez kierowcy"]))
    }

    func testOnlyChangedFieldsAreWritten() {
        let original = makeGroup()
        XCTAssertTrue(original.firestoreChanges(from: original).isEmpty)

        var edited = original
        edited.members[0].name = "Anna"
        edited.members.remove(at: 1)
        XCTAssertEqual(Set(edited.firestoreChanges(from: original).keys),
                       [FieldPath(["members", "z"]), FieldPath(["members", "a"])])

        edited = original
        edited.removeAccess("u2")
        XCTAssertEqual(Set(edited.firestoreChanges(from: original).keys),
                       [FieldPath(["userIDs"]), FieldPath(["inviteCode"])])
    }
}
