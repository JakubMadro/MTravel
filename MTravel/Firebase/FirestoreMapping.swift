import FirebaseFirestore
import Foundation

extension Member {
    init?(id: String, data: [String: Any]) {
        guard let name = data["name"] as? String else { return nil }
        self.init(
            id: id, name: name,
            canDrive: data["canDrive"] as? Bool ?? true,
            isArchived: data["isArchived"] as? Bool ?? false,
            userID: data["userID"] as? String,
            addedAt: (data["addedAt"] as? Timestamp)?.dateValue() ?? .distantPast)
    }

    var firestoreData: [String: Any] {
        var data: [String: Any] = [
            "name": name, "canDrive": canDrive, "isArchived": isArchived, "addedAt": Timestamp(date: addedAt),
        ]
        data["userID"] = userID
        return data
    }
}

extension Ride {
    init?(id: String, data: [String: Any]) {
        guard let date = data["date"] as? Timestamp,
              let driverID = data["driverID"] as? String,
              let passengerIDs = data["passengerIDs"] as? [String]
        else { return nil }
        self.init(id: id, date: date.dateValue(), driverID: driverID,
                  passengerIDs: Set(passengerIDs), note: data["note"] as? String ?? "")
    }

    var firestoreData: [String: Any] {
        ["date": Timestamp(date: date), "driverID": driverID, "passengerIDs": passengerIDs.sorted(), "note": note]
    }
}

extension CarpoolGroup {
    /// Grupa bez przejazdów, bo te są w osobnej kolekcji.
    init?(id: String, data: [String: Any]) {
        guard let name = data["name"] as? String,
              let ownerID = data["ownerID"] as? String,
              let userIDs = data["userIDs"] as? [String],
              let inviteCode = data["inviteCode"] as? String,
              let members = data["members"] as? [String: [String: Any]]
        else { return nil }
        self.init(
            id: id, name: name, ownerID: ownerID, userIDs: userIDs, inviteCode: inviteCode,
            members: members.compactMap { Member(id: $0.key, data: $0.value) }
                .sorted { ($0.addedAt, $0.id) < ($1.addedAt, $1.id) })
    }

    var firestoreData: [String: Any] {
        [
            "name": name, "ownerID": ownerID, "userIDs": userIDs, "inviteCode": inviteCode,
            "members": Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.firestoreData) }),
        ]
    }

    /// Tylko te pola, które zmieniły się względem `original`. Dzięki temu równoczesna
    /// edycja na innym telefonie nie zostaje nadpisana.
    func firestoreChanges(from original: CarpoolGroup) -> [FieldPath: Any] {
        var changes: [FieldPath: Any] = [:]
        if name != original.name { changes[FieldPath(["name"])] = name }
        if ownerID != original.ownerID { changes[FieldPath(["ownerID"])] = ownerID }
        if inviteCode != original.inviteCode { changes[FieldPath(["inviteCode"])] = inviteCode }

        let removedUsers = original.userIDs.filter { !userIDs.contains($0) }
        if !removedUsers.isEmpty { changes[FieldPath(["userIDs"])] = FieldValue.arrayRemove(removedUsers) }

        for member in members where member != original.member(member.id) {
            changes[FieldPath(["members", member.id])] = member.firestoreData
        }
        for member in original.members where self.member(member.id) == nil {
            changes[FieldPath(["members", member.id])] = FieldValue.delete()
        }
        return changes
    }
}
