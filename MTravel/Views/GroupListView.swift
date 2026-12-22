import SwiftUI

struct GroupListView: View {
    @Environment(Session.self) private var session
    @Environment(GroupStore.self) private var store
    @State private var path: [CarpoolGroup.ID] = []
    @State private var newGroup: CarpoolGroup?
    @State private var isJoining = false
    @State private var isDeletingAccount = false

    var body: some View {
        @Bindable var store = store

        NavigationStack(path: $path) {
            List(store.groups) { group in
                NavigationLink(value: group.id) {
                    GroupRow(group: group)
                }
            }
            .overlay {
                if !store.isLoaded {
                    ProgressView()
                } else if store.groups.isEmpty {
                    ContentUnavailableView {
                        Label("Brak grup", systemImage: "car.2")
                    } description: {
                        Text("Dodaj osoby, z którymi jeździsz, a aplikacja podpowie, czyja teraz kolej.")
                    } actions: {
                        Button("Utwórz grupę", action: createGroup)
                            .buttonStyle(.borderedProminent)
                        Button("Mam kod zaproszenia") { isJoining = true }
                    }
                }
            }
            .navigationTitle("Przejazdy")
            .navigationDestination(for: CarpoolGroup.ID.self) { id in
                GroupDetailView(groupID: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Konto", systemImage: "person.crop.circle") {
                        Section(store.userName) {
                            Button("Wyloguj się", systemImage: "rectangle.portrait.and.arrow.right") { session.signOut() }
                            Button("Usuń konto", systemImage: "trash", role: .destructive) { isDeletingAccount = true }
                        }
                    }
                }
                if !store.groups.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Menu("Dodaj", systemImage: "plus") {
                            Button("Nowa grupa", systemImage: "person.3", action: createGroup)
                            Button("Mam kod zaproszenia", systemImage: "ticket") { isJoining = true }
                        }
                    }
                }
            }
        }
        .sheet(item: $newGroup) { group in
            GroupEditorView(group: group, isNew: true, userID: store.userID) { saved in
                store.create(saved)
                path = [saved.id]
            }
        }
        .sheet(isPresented: $isJoining) {
            JoinGroupView { path = [$0] }
        }
        .sheet(isPresented: $isDeletingAccount) {
            DeleteAccountView()
        }
        .alert("Problem z danymi", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private func createGroup() {
        newGroup = CarpoolGroup(
            name: "", ownerID: store.userID, userIDs: [store.userID],
            members: [Member(name: store.userName, userID: store.userID)])
    }
}

private struct GroupRow: View {
    let group: CarpoolGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(group.name).font(.headline)
            if let next = group.suggestedDriver(among: Set(group.activeMembers.map(\.id))) {
                Text("Następny kierowca: \(next.name)")
            }
            Text("\(PolishText.people(group.activeMembers.count)), \(PolishText.rides(group.rides.count))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
