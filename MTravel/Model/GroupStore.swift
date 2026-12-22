import Foundation
import Observation

/// Przechowuje grupy w pamięci i zapisuje każdą zmianę do pliku JSON na telefonie.
@MainActor
@Observable
final class GroupStore {
    private struct Archive: Codable {
        var version = 1
        var groups: [CarpoolGroup]
    }

    private(set) var groups: [CarpoolGroup] = []
    /// Komunikat o problemie z odczytem lub zapisem, pokazywany w alercie.
    var errorMessage: String?

    @ObservationIgnored private let fileURL: URL
    /// Ustawiane, gdy nieczytelnego pliku nie dało się odłożyć na bok: zapis by go zniszczył.
    @ObservationIgnored private var isReadOnly = false

    static var defaultURL: URL { .applicationSupportDirectory.appending(path: "groups.json") }

    init(fileURL: URL = GroupStore.defaultURL) {
        self.fileURL = fileURL
        load()
    }

    func group(_ id: CarpoolGroup.ID) -> CarpoolGroup? { groups.first { $0.id == id } }

    /// Dodaje grupę albo zastępuje istniejącą o tym samym identyfikatorze.
    func save(_ group: CarpoolGroup) {
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            groups[index] = group
        } else {
            groups.append(group)
        }
        persist()
    }

    func deleteGroup(_ id: CarpoolGroup.ID) {
        groups.removeAll { $0.id == id }
        persist()
    }

    func saveRide(_ ride: Ride, in groupID: CarpoolGroup.ID) {
        guard var group = group(groupID) else { return }
        group.save(ride)
        save(group)
    }

    func deleteRide(_ rideID: Ride.ID, in groupID: CarpoolGroup.ID) {
        guard var group = group(groupID) else { return }
        group.rides.removeAll { $0.id == rideID }
        save(group)
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            groups = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: fileURL)).groups
        } catch {
            setAsideUnreadableFile()
        }
    }

    /// Zachowuje nieczytelny plik pod inną nazwą, żeby kolejny zapis go nie nadpisał.
    private func setAsideUnreadableFile() {
        let backup = fileURL.deletingPathExtension()
            .appendingPathExtension("uszkodzony-\(Int(Date.now.timeIntervalSince1970)).json")
        do {
            try FileManager.default.moveItem(at: fileURL, to: backup)
            errorMessage = "Nie udało się odczytać zapisanych danych. Kopia pliku została zachowana na telefonie."
        } catch {
            isReadOnly = true
            errorMessage = "Nie udało się odczytać zapisanych danych. Zmiany nie będą zapisywane, uruchom aplikację ponownie."
        }
    }

    private func persist() {
        guard !isReadOnly else {
            errorMessage = "Zmiana nie została zapisana. Uruchom aplikację ponownie."
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(Archive(groups: groups)).write(to: fileURL, options: .atomic)
        } catch {
            errorMessage = "Nie udało się zapisać zmian: \(error.localizedDescription)"
        }
    }
}
