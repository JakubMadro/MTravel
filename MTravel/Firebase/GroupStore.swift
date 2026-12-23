import FirebaseFirestore
import Foundation
import Observation

/// Grupy zalogowanego konta, na bieżąco synchronizowane z Firestore.
///
/// Zapisy nie czekają na serwer: Firestore pokazuje je od razu, a bez internetu
/// trzyma w kolejce i wysyła po odzyskaniu połączenia.
@MainActor
@Observable
final class GroupStore {
    enum JoinError: LocalizedError {
        case unknownCode

        var errorDescription: String? { "Nie ma grupy z takim kodem. Sprawdź, czy kod jest aktualny." }
    }

    let userID: String
    private(set) var groups: [CarpoolGroup] = []
    private(set) var isLoaded = false
    /// Komunikat o nieudanej operacji, pokazywany w alercie.
    var errorMessage: String?

    @ObservationIgnored private let currentUserName: () -> String
    @ObservationIgnored private let database = Firestore.firestore()
    @ObservationIgnored private var groupsListener: ListenerRegistration?
    @ObservationIgnored private var rideListeners: [CarpoolGroup.ID: ListenerRegistration] = [:]
    @ObservationIgnored private var rides: [CarpoolGroup.ID: [Ride]] = [:]

    var userName: String { currentUserName() }

    init(userID: String, userName: @escaping () -> String) {
        self.userID = userID
        currentUserName = userName
        listenToGroups()
    }

    func group(_ id: CarpoolGroup.ID) -> CarpoolGroup? { groups.first { $0.id == id } }

    /// Kończy nasłuchiwanie, np. po wylogowaniu.
    func stop() {
        groupsListener?.remove()
        groupsListener = nil
        rideListeners.values.forEach { $0.remove() }
        rideListeners = [:]
    }

    /// Komunikat z kodem Firestore, dzięki któremu zgłoszony błąd da się zdiagnozować.
    static func message(_ text: String, for error: Error) -> String {
        "\(text) Sprawdź internet i spróbuj ponownie. (kod \((error as NSError).code))"
    }

    // MARK: - Zmiany

    func create(_ group: CarpoolGroup) {
        let batch = database.batch()
        batch.setData(group.firestoreData, forDocument: reference(group.id))
        batch.setData(["groupID": group.id], forDocument: invite(group.inviteCode))
        commit(batch)
    }

    func update(from original: CarpoolGroup, to edited: CarpoolGroup) {
        guard let batch = updateBatch(from: original, to: edited) else { return }
        commit(batch)
    }

    func save(_ ride: Ride, in groupID: CarpoolGroup.ID) {
        let batch = database.batch()
        batch.setData(ride.firestoreData, forDocument: ridesCollection(groupID).document(ride.id))
        commit(batch)
    }

    func delete(_ ride: Ride, in groupID: CarpoolGroup.ID) {
        let batch = database.batch()
        batch.deleteDocument(ridesCollection(groupID).document(ride.id))
        commit(batch)
    }

    func delete(_ group: CarpoolGroup) {
        perform { try await self.deleteOnServer(group) }
    }

    func leave(_ group: CarpoolGroup) {
        perform { try await self.leaveOnServer(group) }
    }

    /// Dołącza to konto do grupy i zwraca jej identyfikator. Wymaga internetu.
    func join(code: String) async throws -> CarpoolGroup.ID {
        let code = InviteCode.normalized(code)
        guard code.count == InviteCode.length else { throw JoinError.unknownCode }
        let snapshot = try await invite(code).getDocument(source: .server)
        guard let groupID = snapshot.data()?["groupID"] as? String else { throw JoinError.unknownCode }
        if group(groupID) == nil {
            try await reference(groupID).updateData([
                "userIDs": FieldValue.arrayUnion([userID]), "joinCode": code,
            ])
        }
        return groupID
    }

    /// Opuszcza wszystkie grupy przed usunięciem konta. Grupy, w których nie ma nikogo innego, usuwa.
    func leaveAllGroups() async throws {
        let snapshot = try await groupsQuery.getDocuments(source: .server)
        for document in snapshot.documents {
            guard var group = CarpoolGroup(id: document.documentID, data: document.data()) else { continue }
            group.rides = try await fetchRides(group.id)
            try await leaveOnServer(group)
        }
    }

    // MARK: - Firestore

    private var groupsQuery: Query {
        database.collection("groups").whereField("userIDs", arrayContains: userID)
    }

    private func reference(_ id: CarpoolGroup.ID) -> DocumentReference { database.collection("groups").document(id) }
    private func ridesCollection(_ id: CarpoolGroup.ID) -> CollectionReference { reference(id).collection("rides") }
    private func invite(_ code: String) -> DocumentReference { database.collection("invites").document(code) }

    private func updateBatch(from original: CarpoolGroup, to edited: CarpoolGroup) -> WriteBatch? {
        let changes = edited.firestoreChanges(from: original)
        guard !changes.isEmpty else { return nil }
        let batch = database.batch()
        batch.updateData(changes, forDocument: reference(edited.id))
        if edited.inviteCode != original.inviteCode {
            batch.deleteDocument(invite(original.inviteCode))
            batch.setData(["groupID": edited.id], forDocument: invite(edited.inviteCode))
        }
        return batch
    }

    private func leaveOnServer(_ group: CarpoolGroup) async throws {
        guard group.userIDs.contains(where: { $0 != userID }) else {
            try await deleteOnServer(group)
            return
        }
        var edited = group
        edited.leave(userID)
        try await updateBatch(from: group, to: edited)?.commit()
    }

    private func deleteOnServer(_ group: CarpoolGroup) async throws {
        // Jedna paczka zapisów mieści 500 operacji. Grupa idzie na końcu, bo to ona daje dostęp do przejazdów.
        var remaining = try await ridesCollection(group.id).getDocuments(source: .server).documents[...]
        while remaining.count > 400 {
            let batch = database.batch()
            remaining.prefix(400).forEach { batch.deleteDocument($0.reference) }
            try await batch.commit()
            remaining = remaining.dropFirst(400)
        }
        let batch = database.batch()
        remaining.forEach { batch.deleteDocument($0.reference) }
        batch.deleteDocument(invite(group.inviteCode))
        batch.deleteDocument(reference(group.id))
        try await batch.commit()
    }

    private func fetchRides(_ groupID: CarpoolGroup.ID) async throws -> [Ride] {
        try await ridesCollection(groupID).getDocuments(source: .server).documents
            .compactMap { Ride(id: $0.documentID, data: $0.data()) }
    }

    private func commit(_ batch: WriteBatch) {
        perform { try await batch.commit() }
    }

    private func perform(_ operation: @escaping @MainActor () async throws -> Void) {
        Task {
            do {
                try await operation()
            } catch {
                errorMessage = Self.message("Nie udało się zapisać zmiany.", for: error)
            }
        }
    }

    // MARK: - Nasłuchiwanie

    private func listenToGroups() {
        groupsListener = groupsQuery.addSnapshotListener { [weak self] snapshot, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.isLoaded = true
                guard let snapshot else {
                    self.errorMessage = "Nie udało się pobrać grup. Uruchom aplikację ponownie."
                    return
                }
                self.show(snapshot.documents.compactMap { CarpoolGroup(id: $0.documentID, data: $0.data()) })
            }
        }
    }

    private func show(_ newGroups: [CarpoolGroup]) {
        let ids = Set(newGroups.map(\.id))
        for id in rideListeners.keys where !ids.contains(id) {
            rideListeners.removeValue(forKey: id)?.remove()
            rides[id] = nil
        }
        groups = newGroups
            .map { group in
                var group = group
                group.rides = rides[group.id] ?? []
                return group
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        for id in ids where rideListeners[id] == nil { listenToRides(of: id) }
    }

    /// Serwer odrzuca nasłuch grupy, której zapis jeszcze do niego nie dotarł, więc próbujemy ponownie.
    private func listenToRides(of groupID: CarpoolGroup.ID, retryDelay: Duration = .seconds(1)) {
        rideListeners[groupID] = ridesCollection(groupID).addSnapshotListener { [weak self] snapshot, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let snapshot {
                    self.rides[groupID] = snapshot.documents.compactMap { Ride(id: $0.documentID, data: $0.data()) }
                    if let index = self.groups.firstIndex(where: { $0.id == groupID }) {
                        self.groups[index].rides = self.rides[groupID] ?? []
                    }
                } else {
                    Task { [weak self] in
                        try? await Task.sleep(for: retryDelay)
                        guard let self, self.groupsListener != nil, self.group(groupID) != nil else { return }
                        self.rideListeners[groupID]?.remove()
                        self.listenToRides(of: groupID, retryDelay: min(retryDelay * 2, .seconds(60)))
                    }
                }
            }
        }
    }
}
