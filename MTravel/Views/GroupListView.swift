import SwiftUI

struct GroupListView: View {
    @Environment(GroupStore.self) private var store
    @State private var path: [CarpoolGroup.ID] = []
    @State private var newGroup: CarpoolGroup?

    var body: some View {
        @Bindable var store = store

        NavigationStack(path: $path) {
            List(store.groups) { group in
                NavigationLink(value: group.id) {
                    GroupRow(group: group)
                }
            }
            .overlay {
                if store.groups.isEmpty {
                    ContentUnavailableView {
                        Label("Brak grup", systemImage: "car.2")
                    } description: {
                        Text("Dodaj osoby, z którymi jeździsz, a aplikacja podpowie, czyja teraz kolej.")
                    } actions: {
                        Button("Utwórz grupę", action: createGroup)
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Przejazdy")
            .navigationDestination(for: CarpoolGroup.ID.self) { id in
                GroupDetailView(groupID: id)
            }
            .toolbar {
                if !store.groups.isEmpty {
                    Button("Nowa grupa", systemImage: "plus", action: createGroup)
                }
            }
        }
        .sheet(item: $newGroup) { group in
            GroupEditorView(group: group, isNew: true) { saved in
                store.save(saved)
                path = [saved.id]
            }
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
        newGroup = CarpoolGroup(name: "")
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
