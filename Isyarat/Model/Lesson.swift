import Foundation

struct Sign: Identifiable, Hashable, Codable {
    let id: String
    let word: String
}

extension Sign {
    /// Hands at rest or moving without signing. Recording it teaches the app what "no sign" looks like,
    /// so it stops matching random movement to the nearest word.
    static let neutral = Sign(id: "_netral", word: "Netral")
}

struct Lesson {
    let title: String
    let signs: [Sign]
    /// The sentence split into one display token per sign, punctuation included.
    let tokens: [String]

    var sentence: String { tokens.joined(separator: " ") }
}

extension Lesson {
    static let greeting = Lesson(
        title: "Perkenalan",
        signs: [
            Sign(id: "halo", word: "Halo"),
            Sign(id: "saya", word: "Saya"),
            Sign(id: "senang", word: "Senang"),
            Sign(id: "bertemu", word: "Bertemu"),
            Sign(id: "kamu", word: "Kamu"),
        ],
        tokens: ["Halo,", "saya", "senang", "bertemu", "kamu."]
    )
}
