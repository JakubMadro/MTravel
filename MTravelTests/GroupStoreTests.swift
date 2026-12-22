import XCTest
@testable import MTravel

@MainActor
final class GroupStoreTests: XCTestCase {
    private var directory: URL!
    private var fileURL: URL { directory.appending(path: "groups.json") }

    override func setUp() async throws {
        directory = .temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testChangesSurviveReload() {
        let ania = Member(name: "Ania"), bartek = Member(name: "Bartek")
        let group = CarpoolGroup(name: "Praca", members: [ania, bartek])
        let kept = Ride(date: .now, driverID: ania.id, passengerIDs: [bartek.id], note: "Korki")
        let deleted = Ride(date: .now, driverID: bartek.id, passengerIDs: [ania.id])

        let store = GroupStore(fileURL: fileURL)
        store.save(group)
        store.saveRide(kept, in: group.id)
        store.saveRide(deleted, in: group.id)
        store.deleteRide(deleted.id, in: group.id)

        let reloaded = GroupStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.groups, store.groups)
        XCTAssertEqual(reloaded.group(group.id)?.rides, [kept])
        XCTAssertNil(reloaded.errorMessage)

        reloaded.deleteGroup(group.id)
        XCTAssertTrue(GroupStore(fileURL: fileURL).groups.isEmpty)
    }

    func testUnreadableFileIsKeptAsBackup() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let broken = Data("to nie jest JSON".utf8)
        try broken.write(to: fileURL)

        let store = GroupStore(fileURL: fileURL)
        XCTAssertNotNil(store.errorMessage)
        store.save(CarpoolGroup(name: "Nowa"))

        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.count, 2)
        let backup = try XCTUnwrap(files.first { $0.lastPathComponent.contains("uszkodzony") })
        XCTAssertEqual(try Data(contentsOf: backup), broken)
    }
}
