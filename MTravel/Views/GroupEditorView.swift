import SwiftUI

struct GroupEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State var group: CarpoolGroup
    let isNew: Bool
    let onSave: (CarpoolGroup) -> Void

    @State private var newName = ""
    @FocusState private var isAddingMember: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Nazwa") {
                    TextField("Np. Dojazdy do pracy", text: $group.name)
                }

                Section {
                    ForEach($group.members) { $member in
                        if !member.isArchived {
                            MemberRow(member: $member)
                                .swipeActions {
                                    Button("Usuń", systemImage: "trash", role: .destructive) {
                                        group.removeMember(member.id)
                                    }
                                }
                        }
                    }
                    HStack {
                        TextField("Dodaj osobę", text: $newName)
                            .focused($isAddingMember)
                            .submitLabel(.done)
                            .onSubmit(addMember)
                        Button("Dodaj", action: addMember)
                            .disabled(newName.trimmed.isEmpty)
                    }
                } header: {
                    Text("Osoby")
                } footer: {
                    Text("Wyłącz „Prowadzi” osobie, która nie jeździ własnym autem. Przesuń w lewo, aby usunąć osobę.")
                }

                let archived = group.members.filter(\.isArchived)
                if !archived.isEmpty {
                    Section("Poza grupą") {
                        ForEach(archived) { member in
                            HStack {
                                Text(member.name)
                                Spacer()
                                Button("Przywróć") { restore(member.id) }
                            }
                        }
                    }
                }

                if let message = result.validationMessage {
                    Section {
                        Text(message).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(isNew ? "Nowa grupa" : "Edytuj grupę")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        onSave(result)
                        dismiss()
                    }
                    .disabled(result.validationMessage != nil)
                }
            }
        }
    }

    /// Grupa do zapisania, razem z imieniem wpisanym, ale jeszcze niedodanym przyciskiem.
    private var result: CarpoolGroup {
        var result = group
        result.name = result.name.trimmed
        if !newName.trimmed.isEmpty { result.members.append(Member(name: newName)) }
        for index in result.members.indices { result.members[index].name = result.members[index].name.trimmed }
        return result
    }

    private func addMember() {
        guard !newName.trimmed.isEmpty else { return }
        group.members.append(Member(name: newName.trimmed))
        newName = ""
        isAddingMember = true
    }

    private func restore(_ id: Member.ID) {
        guard let index = group.members.firstIndex(where: { $0.id == id }) else { return }
        group.members[index].isArchived = false
    }
}

private struct MemberRow: View {
    @Binding var member: Member

    var body: some View {
        HStack {
            TextField("Imię", text: $member.name)
            Text("Prowadzi")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Toggle("\(member.name) prowadzi", isOn: $member.canDrive)
                .labelsHidden()
        }
    }
}
