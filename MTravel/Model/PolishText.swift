import Foundation

enum PolishText {
    static let locale = Locale(identifier: "pl_PL")

    /// Liczba z rzeczownikiem w odpowiedniej formie: 1 przejazd, 2 przejazdy, 5 przejazdów.
    static func count(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let lastTwo = abs(n) % 100
        let last = lastTwo % 10
        let form = n == 1 ? one : ((2...4).contains(last) && !(12...14).contains(lastTwo) ? few : many)
        return "\(n) \(form)"
    }

    static func rides(_ n: Int) -> String { count(n, "przejazd", "przejazdy", "przejazdów") }
    static func people(_ n: Int) -> String { count(n, "osoba", "osoby", "osób") }

    static func points(_ n: Int) -> String {
        n > 0 ? "+\(n)" : n < 0 ? "−\(-n)" : "0"
    }

    static func day(_ date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Dzisiaj" }
        if calendar.isDateInYesterday(date) { return "Wczoraj" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale))
    }
}

extension CarpoolGroup {
    var inviteText: String {
        "Dołącz do grupy „\(name)” w aplikacji MTravel. Kod zaproszenia: \(InviteCode.formatted(inviteCode))"
    }

    /// Podsumowanie do wysłania na czacie grupy.
    var shareText: String {
        var lines = ["🚗 \(name)"]
        if let next = suggestedDriver(among: Set(activeMembers.map(\.id))) {
            lines.append("Następny kierowca: \(next.name)")
        }
        lines.append("")
        lines.append("Bilans:")
        for standing in standings().filter({ !$0.member.isArchived }).sorted(by: { $0.points > $1.points }) {
            lines.append("\(standing.member.name): \(PolishText.points(standing.points)) (za kierownicą: \(standing.drives))")
        }
        return lines.joined(separator: "\n")
    }
}
