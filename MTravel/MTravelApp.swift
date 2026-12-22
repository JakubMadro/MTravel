import SwiftUI

@main
struct MTravelApp: App {
    @State private var session: Session?

    init() {
        _session = State(initialValue: FirebaseSetup.configure() ? Session() : nil)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let session {
                    RootView().environment(session)
                } else {
                    ContentUnavailableView(
                        "Brak konfiguracji Firebase", systemImage: "externaldrive.badge.xmark",
                        description: Text("Dodaj plik GoogleService-Info.plist do katalogu MTravel i zbuduj aplikację ponownie."))
                }
            }
            .environment(\.locale, PolishText.locale)
        }
    }
}

private struct RootView: View {
    @Environment(Session.self) private var session

    var body: some View {
        switch session.state {
        case .loading:
            ProgressView()
        case .signedOut:
            SignInView()
        case .signedIn(let store):
            GroupListView()
                .environment(store)
                .id(store.userID)
        }
    }
}
