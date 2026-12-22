import FirebaseAuth
import Foundation
import Observation

/// Stan logowania. Każde zalogowane konto dostaje własny `GroupStore`.
@MainActor
@Observable
final class Session {
    enum State {
        case loading
        case signedOut
        case signedIn(GroupStore)
    }

    private(set) var state = State.loading
    @ObservationIgnored private var listener: AuthStateDidChangeListenerHandle?

    init() {
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let userID = user?.uid
            MainActor.assumeIsolated { self?.show(userID: userID) }
        }
    }

    func signIn(email: String, password: String) async throws {
        try await Auth.auth().signIn(withEmail: email, password: password)
    }

    func signUp(name: String, email: String, password: String) async throws {
        let user = try await Auth.auth().createUser(withEmail: email, password: password).user
        let request = user.createProfileChangeRequest()
        request.displayName = name
        // Konto już istnieje, więc brak imienia nie może przerwać rejestracji.
        try? await request.commitChanges()
    }

    func resetPassword(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }

    func signOut() {
        try? Auth.auth().signOut()
    }

    /// Hasło jest potrzebne, bo Firebase usuwa konto tylko tuż po zalogowaniu.
    func deleteAccount(password: String) async throws {
        guard let user = Auth.auth().currentUser, let email = user.email,
              case .signedIn(let store) = state else { return }
        try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
        try await store.leaveAllGroups()
        try await user.delete()
    }

    static func message(for error: Error) -> String {
        let error = error as NSError
        guard error.domain == AuthErrors.domain, let code = AuthErrorCode(rawValue: error.code) else {
            return "Coś poszło nie tak (kod \(error.domain) \(error.code)). Spróbuj ponownie."
        }
        switch code {
        case .invalidEmail: return "To nie jest poprawny adres e-mail."
        case .wrongPassword, .invalidCredential, .userNotFound: return "Nieprawidłowy e-mail lub hasło."
        case .emailAlreadyInUse: return "Konto z tym adresem już istnieje. Zaloguj się."
        case .weakPassword: return "Hasło musi mieć co najmniej 6 znaków."
        case .networkError: return "Brak połączenia z internetem."
        case .tooManyRequests: return "Za dużo prób. Odczekaj chwilę i spróbuj ponownie."
        case .userDisabled: return "To konto zostało zablokowane."
        default: return "Coś poszło nie tak (kod \(error.code)). Spróbuj ponownie."
        }
    }

    private func show(userID: String?) {
        if case .signedIn(let store) = state {
            if store.userID == userID { return }
            store.stop()
        }
        guard let userID else {
            state = .signedOut
            return
        }
        state = .signedIn(GroupStore(userID: userID) {
            let user = Auth.auth().currentUser
            let name = user?.displayName ?? user?.email?.components(separatedBy: "@").first ?? ""
            return name.isEmpty ? "Ja" : name
        })
    }
}
