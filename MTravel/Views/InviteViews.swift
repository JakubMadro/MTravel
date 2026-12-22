import SwiftUI

struct InviteView: View {
    @Environment(\.dismiss) private var dismiss

    let group: CarpoolGroup

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text(InviteCode.formatted(group.inviteCode))
                    .font(.largeTitle.monospaced().bold())
                    .textSelection(.enabled)
                    .accessibilityIdentifier("inviteCode")
                Text("Druga osoba zakłada konto w MTravel, wybiera „Mam kod zaproszenia” i wpisuje ten kod.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                ShareLink(item: group.inviteText) {
                    Text("Wyślij zaproszenie").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
            .navigationTitle("Zaproś do grupy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct JoinGroupView: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let onJoin: (CarpoolGroup.ID) -> Void

    @State private var code = ""
    @State private var message: String?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Kod zaproszenia", text: $code)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.title3.monospaced())
                } footer: {
                    Text(message ?? "Kod znajdziesz w grupie, pod przyciskiem „Zaproś”.")
                }
            }
            .navigationTitle("Dołącz do grupy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Dołącz", action: join)
                        .disabled(isWorking || InviteCode.normalized(code).count != InviteCode.length)
                }
            }
        }
    }

    private func join() {
        isWorking = true
        Task {
            do {
                let groupID = try await store.join(code: code)
                dismiss()
                onJoin(groupID)
            } catch let error as GroupStore.JoinError {
                message = error.localizedDescription
            } catch {
                message = "Nie udało się dołączyć. Sprawdź internet i spróbuj ponownie."
            }
            isWorking = false
        }
    }
}
