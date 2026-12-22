import SwiftUI

@main
struct MTravelApp: App {
    @State private var store = MTravelApp.makeStore()

    var body: some Scene {
        WindowGroup {
            GroupListView()
                .environment(store)
                .environment(\.locale, PolishText.locale)
        }
    }

    private static func makeStore() -> GroupStore {
        #if DEBUG
        // Testy interfejsu startują zawsze z pustymi danymi.
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            return GroupStore(fileURL: .temporaryDirectory.appending(path: "\(UUID().uuidString).json"))
        }
        #endif
        return GroupStore()
    }
}
