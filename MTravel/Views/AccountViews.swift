import SwiftUI

struct SignInView: View {
    @Environment(Session.self) private var session

    @State private var isNewAccount = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var message: String?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            Form {
                Picker("Konto", selection: $isNewAccount) {
                    Text("Logowanie").tag(false)
                    Text("Nowe konto").tag(true)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                Section {
                    if isNewAccount {
                        TextField("Imię", text: $name)
                            .textContentType(.givenName)
                    }
                    TextField("E-mail", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    passwordField
                } footer: {
                    if let message {
                        Text(message)
                    } else if isNewAccount {
                        Text("Imię zobaczą osoby z Twoich grup. Hasło musi mieć co najmniej 6 znaków.")
                    }
                }

                Section {
                    Button(action: submit) {
                        Text(isNewAccount ? "Załóż konto" : "Zaloguj się").frame(maxWidth: .infinity)
                    }
                    .disabled(isWorking || email.trimmed.isEmpty || password.isEmpty || (isNewAccount && name.trimmed.isEmpty))

                    if !isNewAccount {
                        Button("Nie pamiętam hasła", action: resetPassword)
                            .frame(maxWidth: .infinity)
                            .disabled(isWorking || email.trimmed.isEmpty)
                    }
                }
            }
            .navigationTitle("MTravel")
            .onChange(of: isNewAccount) { message = nil }
        }
    }

    @ViewBuilder
    private var passwordField: some View {
        #if DEBUG
        // Pole SecureField wywołuje systemowe okno „Zapisać hasło?”, które w losowym
        // momencie zasłania ekran i psuje testy interfejsu.
        if FirebaseSetup.usesEmulators {
            TextField("Hasło", text: $password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        } else {
            SecureField("Hasło", text: $password).textContentType(.password)
        }
        #else
        SecureField("Hasło", text: $password).textContentType(.password)
        #endif
    }

    private func submit() {
        run {
            if isNewAccount {
                try await session.signUp(name: name.trimmed, email: email.trimmed, password: password)
            } else {
                try await session.signIn(email: email.trimmed, password: password)
            }
        }
    }

    private func resetPassword() {
        run {
            try await session.resetPassword(email: email.trimmed)
            message = "Jeśli istnieje konto z tym adresem, wysłaliśmy na nie link do zmiany hasła."
        }
    }

    private func run(_ operation: @escaping () async throws -> Void) {
        isWorking = true
        message = nil
        Task {
            do {
                try await operation()
            } catch {
                message = Session.message(for: error)
            }
            isWorking = false
        }
    }
}

struct DeleteAccountView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var message: String?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Hasło", text: $password)
                        .textContentType(.password)
                    Button("Usuń konto", role: .destructive, action: delete)
                        .disabled(password.isEmpty || isWorking)
                } footer: {
                    Text(message ?? "Opuścisz wszystkie grupy. Twoje przejazdy zostaną w ich historii, a grupy, w których nikogo poza Tobą nie ma, znikną. Tego nie da się cofnąć.")
                }
            }
            .navigationTitle("Usuń konto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
            }
        }
        .interactiveDismissDisabled(isWorking)
    }

    private func delete() {
        isWorking = true
        Task {
            do {
                try await session.deleteAccount(password: password)
            } catch {
                message = Session.message(for: error)
            }
            isWorking = false
        }
    }
}
