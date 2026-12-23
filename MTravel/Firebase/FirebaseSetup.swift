import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation

enum FirebaseSetup {
    /// Zwraca `false`, gdy w aplikacji brakuje pliku GoogleService-Info.plist.
    static func configure() -> Bool {
        #if DEBUG
        if usesEmulators {
            useEmulators()
            return true
        }
        #endif
        guard let options = FirebaseOptions.defaultOptions() else { return false }
        FirebaseApp.configure(options: options)
        return true
    }

    #if DEBUG
    static let usesEmulators = ProcessInfo.processInfo.arguments.contains("-emulator")

    /// Lokalne emulatory z katalogu `firebase`, z danymi tylko w pamięci.
    private static func useEmulators() {
        let options = FirebaseOptions(
            googleAppID: "1:123456789012:ios:0123456789abcdef012345", gcmSenderID: "123456789012")
        options.apiKey = "AIza" + String(repeating: "0", count: 35)
        options.projectID = "demo-mtravel"
        FirebaseApp.configure(options: options)

        Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
        try? Auth.auth().signOut()

        let firestore = Firestore.firestore()
        firestore.useEmulator(withHost: "127.0.0.1", port: 8080)
        let settings = firestore.settings
        settings.cacheSettings = MemoryCacheSettings()
        settings.isSSLEnabled = false // Emulator nie obsługuje szyfrowania.
        firestore.settings = settings
    }
    #endif
}
