// Swift 5.10 / iOS 17 — domain models, provider-agnostic
import Foundation

struct Student: Codable, Hashable {
    var fullName: String
    var firstName: String
    var className: String
    var school: String
}

struct Subject: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var symbol: String   // SF Symbol
    var teacher: String
}

struct Grade: Identifiable, Codable, Hashable {
    let id: String
    let subjectID: String
    let value: Int       // 1...5
    let weight: Int      // >= 1
    let kind: String
    let date: Date
}

struct Lesson: Identifiable, Codable, Hashable {
    let id: String
    let subjectID: String
    let number: Int
    let start: Date
    let end: Date
    let room: String
}

struct Homework: Identifiable, Codable, Hashable {
    let id: String
    let subjectID: String
    let text: String
    let due: Date
}

struct DiarySnapshot: Codable {
    var student: Student
    var subjects: [Subject]
    var grades: [Grade]
    var lessons: [Lesson]
    var homework: [Homework]

    func subject(_ id: String) -> Subject? { subjects.first { $0.id == id } }
    func name(_ id: String) -> String { subject(id)?.name ?? "Предмет" }
}

extension Array where Element == Grade {
    /// Weighted mean; nil when there are no grades.
    var weightedAverage: Double? {
        let w = reduce(0) { $0 + $1.weight }
        guard w > 0 else { return nil }
        return Double(reduce(0) { $0 + $1.value * $1.weight }) / Double(w)
    }
}

func formatAverage(_ value: Double?) -> String {
    guard let value else { return "—" }
    return value.formatted(.number.precision(.fractionLength(2)))
}

enum Fmt {
    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = format
        return f
    }
    static let time = make("HH:mm")
    static let dayLong = make("EEEE, d MMMM")
    static let dayShort = make("EE")
    static let dayMonth = make("d MMM")
}
