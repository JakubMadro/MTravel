import Foundation

struct Member: Identifiable, Hashable {
    var id = UUID().uuidString
    var name: String
    /// Osoba bez auta lub prawa jazdy nie jest proponowana jako kierowca.
    var canDrive = true
    /// Osoba, która odeszła z grupy, ale występuje w historii przejazdów.
    var isArchived = false
    /// Konto, z którego korzysta ta osoba. Osoba bez aplikacji go nie ma.
    var userID: String?
    var addedAt = Date.now
}

struct Ride: Identifiable, Hashable {
    var id = UUID().uuidString
    var date: Date
    var driverID: Member.ID
    var passengerIDs: Set<Member.ID>
    var note = ""
}

struct CarpoolGroup: Identifiable, Hashable {
    var id = UUID().uuidString
    var name: String
    /// Konto, które może usunąć grupę i odłączać z niej innych.
    var ownerID: String
    /// Konta z dostępem do grupy.
    var userIDs: [String]
    var inviteCode = InviteCode.random()
    var members: [Member] = []
    var rides: [Ride] = []
}

/// Bilans jednej osoby w grupie.
struct Standing: Identifiable, Equatable {
    var member: Member
    /// Kierowca dostaje +1 za każdego pasażera, a pasażer −1 za podwiezienie,
    /// więc suma punktów w grupie zawsze wynosi zero.
    var points = 0
    var drives = 0
    var lastDrive: Date?

    var id: Member.ID { member.id }
}

extension CarpoolGroup {
    var activeMembers: [Member] { members.filter { !$0.isArchived } }

    var ridesNewestFirst: [Ride] { rides.sorted { $0.date > $1.date } }

    func member(_ id: Member.ID) -> Member? { members.first { $0.id == id } }

    func name(of id: Member.ID) -> String { member(id)?.name ?? "?" }

    /// Nazwy pasażerów w kolejności z listy osób w grupie.
    func passengerNames(of ride: Ride) -> String {
        members.filter { ride.passengerIDs.contains($0.id) }.map(\.name).joined(separator: ", ")
    }

    /// Bilans wszystkich osób, w kolejności z listy grupy.
    func standings(excluding excludedRide: Ride.ID? = nil) -> [Standing] {
        var result = members.map { Standing(member: $0) }
        let index = Dictionary(uniqueKeysWithValues: members.enumerated().map { ($1.id, $0) })

        for ride in rides where ride.id != excludedRide {
            if let driver = index[ride.driverID] {
                result[driver].points += ride.passengerIDs.count
                result[driver].drives += 1
                result[driver].lastDrive = max(result[driver].lastDrive ?? .distantPast, ride.date)
            }
            for passenger in ride.passengerIDs.compactMap({ index[$0] }) {
                result[passenger].points -= 1
            }
        }
        return result
    }

    /// Kolejka kierowców wśród jadących: najniższy bilans, a przy remisie ten,
    /// kto najdawniej prowadził. Pełny remis rozstrzyga kolejność na liście grupy.
    func driverQueue(among attendees: Set<Member.ID>, excluding excludedRide: Ride.ID? = nil) -> [Standing] {
        standings(excluding: excludedRide)
            .filter { attendees.contains($0.id) && $0.member.canDrive }
            .enumerated()
            .sorted { a, b in
                let lhs = (a.element.points, a.element.lastDrive ?? .distantPast, a.offset)
                let rhs = (b.element.points, b.element.lastDrive ?? .distantPast, b.offset)
                return lhs < rhs
            }
            .map(\.element)
    }

    func suggestedDriver(among attendees: Set<Member.ID>, excluding excludedRide: Ride.ID? = nil) -> Member? {
        driverQueue(among: attendees, excluding: excludedRide).first?.member
    }

    /// Ostatni przejazd zapisany w danym dniu.
    func ride(on day: Date, excluding excludedRide: Ride.ID? = nil, calendar: Calendar = .current) -> Ride? {
        ridesNewestFirst.first { $0.id != excludedRide && calendar.isDate($0.date, inSameDayAs: day) }
    }

    func member(forUser userID: String) -> Member? { members.first { $0.userID == userID } }

    /// Konta, które dołączyły kodem, ale nie wskazały jeszcze, kim są w grupie.
    var unassignedUserIDs: [String] {
        userIDs.filter { member(forUser: $0) == nil }
    }

    /// Właściciel może usunąć każdego oprócz siebie, a pozostali tylko osoby bez konta.
    func canRemove(_ member: Member, asUser userID: String) -> Bool {
        member.userID == nil || (userID == ownerID && member.userID != userID)
    }

    /// Usuwa osobę i odbiera jej dostęp. Jeśli ma już przejazdy, zostaje w archiwum,
    /// żeby nie zmienić bilansu innych.
    mutating func removeMember(_ id: Member.ID) {
        if let userID = member(id)?.userID { removeAccess(userID) }
        archiveOrDelete(id)
    }

    /// Odłącza konto i wymienia kod, żeby nie dało się wrócić ze starym zaproszeniem.
    mutating func removeAccess(_ userID: String) {
        userIDs.removeAll { $0 == userID }
        inviteCode = InviteCode.random()
    }

    /// Konto samo opuszcza grupę. Własność przechodzi na najdłużej obecne z pozostałych kont.
    mutating func leave(_ userID: String) {
        userIDs.removeAll { $0 == userID }
        if ownerID == userID, let next = userIDs.first { ownerID = next }
        if let member = member(forUser: userID) { archiveOrDelete(member.id) }
    }

    /// Imię z dopisanym numerem, jeśli ktoś w grupie już takie nosi.
    func uniqueName(_ name: String) -> String {
        let taken = Set(activeMembers.map { $0.name.trimmed.lowercased() })
        let candidates = [name] + (2...members.count + 2).map { "\(name) \($0)" }
        return candidates.first { !taken.contains($0.lowercased()) } ?? name
    }

    private mutating func archiveOrDelete(_ id: Member.ID) {
        guard let index = members.firstIndex(where: { $0.id == id }) else { return }
        members[index].userID = nil
        if rides.contains(where: { $0.driverID == id || $0.passengerIDs.contains(id) }) {
            members[index].isArchived = true
        } else {
            members.remove(at: index)
        }
    }

    /// Powód, dla którego grupy nie można zapisać, albo `nil`, gdy wszystko jest w porządku.
    var validationMessage: String? {
        let names = activeMembers.map { $0.name.trimmed.lowercased() }
        if name.trimmed.isEmpty { return "Podaj nazwę grupy." }
        if names.contains("") { return "Każda osoba musi mieć imię." }
        if names.count < 2 { return "Dodaj co najmniej dwie osoby." }
        if Set(names).count < names.count { return "Dwie osoby mają to samo imię. Dopisz np. inicjał." }
        if !activeMembers.contains(where: \.canDrive) { return "Ktoś w grupie musi móc prowadzić." }
        return nil
    }
}

enum InviteCode {
    /// Bez znaków, które łatwo pomylić: 0 i O, 1 i I.
    private static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    static let length = 8

    static func random() -> String {
        String((0..<length).map { _ in alphabet.randomElement()! })
    }

    /// Kod z tekstu wpisanego przez użytkownika, np. „abcd-2345”.
    static func normalized(_ text: String) -> String {
        text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    static func formatted(_ code: String) -> String {
        "\(code.prefix(4))-\(code.dropFirst(4))"
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
