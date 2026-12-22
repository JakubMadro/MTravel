import SwiftUI

/// Przejazd w trakcie edycji: jadący razem z kierowcą, którego można jeszcze zmienić.
struct RideDraft: Identifiable {
    var id = UUID().uuidString
    var isNew = true
    var date: Date
    var driverID: Member.ID
    var attendeeIDs: Set<Member.ID>
    var note = ""

    init(date: Date, driverID: Member.ID, attendeeIDs: Set<Member.ID>) {
        self.date = date
        self.driverID = driverID
        self.attendeeIDs = attendeeIDs
    }

    init(ride: Ride) {
        id = ride.id
        isNew = false
        date = ride.date
        driverID = ride.driverID
        attendeeIDs = ride.passengerIDs.union([ride.driverID])
        note = ride.note
    }

    var isValid: Bool { attendeeIDs.contains(driverID) && attendeeIDs.count >= 2 }

    var ride: Ride {
        Ride(id: id, date: date, driverID: driverID,
             passengerIDs: attendeeIDs.subtracting([driverID]), note: note.trimmed)
    }
}

struct RideEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let group: CarpoolGroup
    @State var draft: RideDraft
    let onSave: (Ride) -> Void

    /// Archiwalne osoby widać tylko w przejazdach, w których brały udział.
    @State private var people: [Member] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Data", selection: $draft.date, displayedComponents: .date)
                } footer: {
                    if let other = group.ride(on: draft.date, excluding: draft.id) {
                        Text("W tym dniu jest już zapisany przejazd. Kierowca: \(group.name(of: other.driverID)).")
                    }
                }

                Section {
                    Picker("Kierowca", selection: $draft.driverID) {
                        ForEach(people.filter { $0.canDrive || $0.id == draft.driverID }) { member in
                            Text(member.name).tag(member.id)
                        }
                    }
                } footer: {
                    if let suggested = group.suggestedDriver(among: draft.attendeeIDs, excluding: draft.id),
                       suggested.id != draft.driverID {
                        Text("Według bilansu kolej na: \(suggested.name).")
                    }
                }

                Section {
                    ForEach(people.filter { $0.id != draft.driverID }) { member in
                        Toggle(member.name, isOn: Binding(
                            get: { draft.attendeeIDs.contains(member.id) },
                            set: { isGoing in
                                if isGoing { draft.attendeeIDs.insert(member.id) } else { draft.attendeeIDs.remove(member.id) }
                            }
                        ))
                    }
                } header: {
                    Text("Pasażerowie")
                } footer: {
                    if !draft.isValid { Text("Zaznacz co najmniej jednego pasażera.") }
                }

                Section {
                    TextField("Notatka (opcjonalnie)", text: $draft.note)
                }
            }
            .navigationTitle(draft.isNew ? "Nowy przejazd" : "Edytuj przejazd")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        onSave(draft.ride)
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                }
            }
            .onAppear {
                people = group.members.filter { !$0.isArchived || draft.attendeeIDs.contains($0.id) }
            }
            // Wybrany kierowca na pewno jedzie, a poprzedni zostaje pasażerem.
            .onChange(of: draft.driverID) { _, driverID in
                draft.attendeeIDs.insert(driverID)
            }
        }
    }
}
