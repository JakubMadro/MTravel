import SwiftUI

struct GroupDetailView: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let groupID: CarpoolGroup.ID

    /// Osoby, które tym razem nie jadą. Domyślnie jadą wszyscy.
    @State private var absentIDs: Set<Member.ID> = []
    @State private var editedRide: RideDraft?
    @State private var editedGroup: CarpoolGroup?
    @State private var isInviting = false
    @State private var isConfirmingLeave = false
    @State private var isConfirmingDelete = false

    var body: some View {
        Group {
            if let group = store.group(groupID) {
                content(group)
            } else {
                ProgressView()
            }
        }
        // Grupa zniknęła: ktoś ją usunął albo to konto straciło do niej dostęp.
        .onChange(of: store.group(groupID) == nil) { _, isGone in
            if isGone { dismiss() }
        }
    }

    private func displayName(_ member: Member) -> String {
        member.userID == store.userID ? "\(member.name) (Ty)" : member.name
    }

    private func content(_ group: CarpoolGroup) -> some View {
        List {
            if group.member(forUser: store.userID) == nil { identitySection(group) }
            nextRideSection(group)
            standingsSection(group)
            historySection(group)
        }
        .navigationTitle(group.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Zaproś", systemImage: "person.badge.plus") { isInviting = true }
                Menu("Więcej", systemImage: "ellipsis") {
                    ShareLink(item: group.shareText) {
                        Label("Wyślij podsumowanie", systemImage: "square.and.arrow.up")
                    }
                    Button("Edytuj grupę", systemImage: "pencil") { editedGroup = group }
                    if group.userIDs.count > 1 {
                        Button("Opuść grupę", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            isConfirmingLeave = true
                        }
                    }
                    if group.ownerID == store.userID {
                        Button("Usuń grupę", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                    }
                }
            }
        }
        .sheet(item: $editedRide) { draft in
            RideEditorView(group: group, draft: draft) { ride in
                store.save(ride, in: groupID)
                absentIDs = []
            }
        }
        .sheet(item: $editedGroup) { original in
            GroupEditorView(group: original, isNew: false, userID: store.userID) { edited in
                store.update(from: original, to: edited)
            }
        }
        .sheet(isPresented: $isInviting) {
            InviteView(group: group)
        }
        .alert("Opuścić grupę „\(group.name)”?", isPresented: $isConfirmingLeave) {
            Button("Opuść", role: .destructive) { store.leave(group) }
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("Twoje przejazdy zostaną w historii grupy. Wrócić można tylko z kodem zaproszenia.")
        }
        .alert("Usunąć grupę „\(group.name)”?", isPresented: $isConfirmingDelete) {
            Button("Usuń", role: .destructive) {
                store.delete(group)
            }
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("Zniknie u wszystkich, razem z historią przejazdów. Tego nie da się cofnąć.")
        }
    }

    // MARK: - Kim jesteś

    private func identitySection(_ group: CarpoolGroup) -> some View {
        Section {
            ForEach(group.activeMembers.filter { $0.userID == nil }) { member in
                Button("To ja: \(member.name)") {
                    var edited = group
                    if let index = edited.members.firstIndex(of: member) {
                        edited.members[index].userID = store.userID
                    }
                    store.update(from: group, to: edited)
                }
            }
            Button("Dodaj mnie jako nową osobę") {
                var edited = group
                edited.members.append(Member(name: group.uniqueName(store.userName), userID: store.userID))
                store.update(from: group, to: edited)
            }
        } header: {
            Text("Kim jesteś w tej grupie?")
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
                Text(driver.map(displayName) ?? "Brak kierowcy")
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
                Toggle(displayName(member), isOn: Binding(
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
                        Text(displayName(standing.member))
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
                        store.delete(ride, in: groupID)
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
