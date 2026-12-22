import SwiftUI

struct GroupDetailView: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let groupID: CarpoolGroup.ID

    /// Osoby, które tym razem nie jadą. Domyślnie jadą wszyscy.
    @State private var absentIDs: Set<Member.ID> = []
    @State private var editedRide: RideDraft?
    @State private var editedGroup: CarpoolGroup?
    @State private var isConfirmingDelete = false

    var body: some View {
        if let group = store.group(groupID) {
            content(group)
        }
    }

    private func content(_ group: CarpoolGroup) -> some View {
        List {
            nextRideSection(group)
            standingsSection(group)
            historySection(group)
        }
        .navigationTitle(group.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ShareLink(item: group.shareText) {
                    Label("Wyślij podsumowanie", systemImage: "square.and.arrow.up")
                }
                Menu("Więcej", systemImage: "ellipsis") {
                    Button("Edytuj grupę", systemImage: "pencil") { editedGroup = group }
                    Button("Usuń grupę", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                }
            }
        }
        .sheet(item: $editedRide) { draft in
            RideEditorView(group: group, draft: draft) { ride in
                store.saveRide(ride, in: groupID)
                absentIDs = []
            }
        }
        .sheet(item: $editedGroup) { group in
            GroupEditorView(group: group, isNew: false, onSave: store.save)
        }
        .alert("Usunąć grupę „\(group.name)”?", isPresented: $isConfirmingDelete) {
            Button("Usuń", role: .destructive) {
                dismiss()
                store.deleteGroup(groupID)
            }
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("Zniknie też cała historia przejazdów. Tego nie da się cofnąć.")
        }
    }

    // MARK: - Następny przejazd

    private func nextRideSection(_ group: CarpoolGroup) -> some View {
        let attendees = Set(group.activeMembers.map(\.id)).subtracting(absentIDs)
        let driver = group.suggestedDriver(among: attendees)

        return Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("Teraz kolej na")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(driver?.name ?? "Brak kierowcy")
                    .font(.largeTitle.bold())
                    .accessibilityIdentifier("nextDriver")
                if let today = group.ride(on: .now) {
                    Text("Dzisiejszy kierowca: \(group.name(of: today.driverID))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            ForEach(group.activeMembers) { member in
                Toggle(member.name, isOn: Binding(
                    get: { !absentIDs.contains(member.id) },
                    set: { isGoing in
                        if isGoing { absentIDs.remove(member.id) } else { absentIDs.insert(member.id) }
                    }
                ))
            }

            Button {
                if let driver {
                    editedRide = RideDraft(date: .now, driverID: driver.id, attendeeIDs: attendees)
                }
            } label: {
                Text("Zapisz przejazd").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(driver == nil || attendees.count < 2)
            .listRowSeparator(.hidden)
        } header: {
            Text("Kto jedzie?")
        } footer: {
            if driver == nil || attendees.count < 2 {
                Text("Zaznacz co najmniej dwie osoby, w tym kogoś, kto może prowadzić.")
            }
        }
    }

    // MARK: - Bilans

    private func standingsSection(_ group: CarpoolGroup) -> some View {
        Section {
            ForEach(group.standings().filter { !$0.member.isArchived }.sorted { $0.points > $1.points }) { standing in
                HStack {
                    VStack(alignment: .leading) {
                        Text(standing.member.name)
                        Text("Za kierownicą: \(standing.drives)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(PolishText.points(standing.points))
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(standing.points < 0 ? Color.red : standing.points > 0 ? .green : .secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Bilans")
        } footer: {
            Text("Kierowca dostaje +1 za każdą podwiezioną osobę, a pasażer −1 za przejazd. Prowadzi osoba z najniższym bilansem.")
        }
    }

    // MARK: - Historia

    private func historySection(_ group: CarpoolGroup) -> some View {
        Section("Historia") {
            if group.rides.isEmpty {
                Text("Nie ma jeszcze zapisanych przejazdów.")
                    .foregroundStyle(.secondary)
            }
            ForEach(group.ridesNewestFirst) { ride in
                Button {
                    editedRide = RideDraft(ride: ride)
                } label: {
                    RideRow(group: group, ride: ride)
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button("Usuń", systemImage: "trash", role: .destructive) {
                        store.deleteRide(ride.id, in: groupID)
                    }
                }
            }
        }
    }
}

private struct RideRow: View {
    let group: CarpoolGroup
    let ride: Ride

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(PolishText.day(ride.date))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Label(group.name(of: ride.driverID), systemImage: "steeringwheel")
                .font(.headline)
            Text("Pasażerowie: \(group.passengerNames(of: ride))")
                .font(.subheadline)
            if !ride.note.isEmpty {
                Text(ride.note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Otwiera edycję przejazdu")
    }
}
