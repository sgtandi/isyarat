import SwiftUI

/// One lesson in the course list. Only lessons with a `Lesson` behind them can be practised.
struct CourseLesson: Identifiable, Hashable {
    let id: String
    let unit: String
    let number: Int
    let sentence: String
    let words: [String]
    var lesson: Lesson?

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var kicker: String { "\(unit) · Pelajaran \(number)" }
}

extension CourseLesson {
    static let all: [CourseLesson] = [
        CourseLesson(id: "p1", unit: "Perkenalan", number: 1, sentence: "Halo, saya senang bertemu kamu.",
                     words: Lesson.greeting.signs.map(\.word), lesson: .greeting),
        CourseLesson(id: "p2", unit: "Perkenalan", number: 2, sentence: "Siapa nama kamu?",
                     words: ["Siapa", "Nama", "Kamu"], lesson: .askName),
        CourseLesson(id: "p3", unit: "Perkenalan", number: 3, sentence: "Sampai jumpa besok.",
                     words: ["Sampai", "Jumpa", "Besok"], lesson: .goodbye),
        CourseLesson(id: "k1", unit: "Keluarga", number: 1, sentence: "Ini ibu saya.",
                     words: ["Ini", "Ibu", "Saya"], lesson: .mother),
    ]

    var next: CourseLesson? {
        guard let i = Self.all.firstIndex(of: self), i + 1 < Self.all.count else { return nil }
        return Self.all[i + 1]
    }
}

extension Lesson {
    static let askName = Lesson(
        title: "Perkenalan",
        signs: [Sign(id: "siapa", word: "Siapa"), Sign(id: "nama", word: "Nama"), Sign(id: "kamu", word: "Kamu")],
        tokens: ["Siapa", "nama", "kamu?"])
    static let goodbye = Lesson(
        title: "Perkenalan",
        signs: [Sign(id: "sampai", word: "Sampai"), Sign(id: "jumpa", word: "Jumpa"), Sign(id: "besok", word: "Besok")],
        tokens: ["Sampai", "jumpa", "besok."])
    static let mother = Lesson(
        title: "Keluarga",
        signs: [Sign(id: "ini", word: "Ini"), Sign(id: "ibu", word: "Ibu"), Sign(id: "saya", word: "Saya")],
        tokens: ["Ini", "ibu", "saya."])
}

/// What the user has finished, kept on the device.
final class CourseProgress: ObservableObject {
    @AppStorage("completedLessons") private var stored = ""
    @AppStorage("practiceDays") private var storedDays = ""

    var completed: Set<String> { Set(stored.split(separator: ",").map(String.init)) }

    func isDone(_ l: CourseLesson) -> Bool { completed.contains(l.id) }

    /// The first lesson not done yet: the one the home screen opens up.
    var current: CourseLesson { CourseLesson.all.first { !isDone($0) } ?? CourseLesson.all[0] }

    func complete(_ l: CourseLesson) {
        objectWillChange.send()
        var set = completed
        set.insert(l.id)
        stored = set.sorted().joined(separator: ",")
        let today = Self.dayKey(.now)
        var days = practiceDays
        days.insert(today)
        storedDays = days.sorted().joined(separator: ",")
    }

    func reset() {
        objectWillChange.send()
        stored = ""
        storedDays = ""
    }

    var practiceDays: Set<String> { Set(storedDays.split(separator: ",").map(String.init)) }

    /// Days in a row up to today (or yesterday, so the streak survives until tonight).
    var streak: Int {
        let days = practiceDays
        var day = Calendar.current.startOfDay(for: .now)
        if !days.contains(Self.dayKey(day)) { day = Calendar.current.date(byAdding: .day, value: -1, to: day)! }
        var n = 0
        while days.contains(Self.dayKey(day)) {
            n += 1
            day = Calendar.current.date(byAdding: .day, value: -1, to: day)!
        }
        return n
    }

    var signsLearned: Int {
        Set(CourseLesson.all.filter(isDone).flatMap(\.words)).count
    }

    static func dayKey(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
}
