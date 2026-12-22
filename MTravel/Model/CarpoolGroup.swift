import Foundation

struct Member: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    /// Osoba bez auta lub prawa jazdy nie jest proponowana jako kierowca.
    var canDrive = true
    /// Osoba, która odeszła z grupy, ale występuje w historii przejazdów.
    var isArchived = false
}

struct Ride: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var driverID: Member.ID
    var passengerIDs: Set<Member.ID>
    var note = ""
}

struct CarpoolGroup: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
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
    func ride(on day: Date, calendar: Calendar = .current) -> Ride? {
        ridesNewestFirst.first { calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Dodaje przejazd albo zastępuje istniejący o tym samym identyfikatorze.
    mutating func save(_ ride: Ride) {
        if let index = rides.firstIndex(where: { $0.id == ride.id }) {
            rides[index] = ride
        } else {
            rides.append(ride)
        }
    }

    /// Usuwa osobę. Jeśli ma już przejazdy, tylko ją archiwizuje, żeby nie zmienić bilansu innych.
    mutating func removeMember(_ id: Member.ID) {
        guard let index = members.firstIndex(where: { $0.id == id }) else { return }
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

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
