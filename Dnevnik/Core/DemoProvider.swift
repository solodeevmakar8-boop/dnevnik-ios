// Swift 5.10 / iOS 17 — deterministic demo data so every screen and the notification path work offline
import Foundation

private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

struct DemoProvider: DiaryProvider {
    private static let injectedKey = "demo.injected.grades"

    static let subjects: [Subject] = [
        .init(id: "algebra", name: "Алгебра", symbol: "function", teacher: "Н. А. Соколова"),
        .init(id: "geometry", name: "Геометрия", symbol: "triangle", teacher: "Н. А. Соколова"),
        .init(id: "rus", name: "Русский язык", symbol: "text.book.closed", teacher: "Е. В. Орлова"),
        .init(id: "lit", name: "Литература", symbol: "books.vertical", teacher: "Е. В. Орлова"),
        .init(id: "eng", name: "Английский язык", symbol: "globe", teacher: "М. Д. Кларк"),
        .init(id: "phys", name: "Физика", symbol: "atom", teacher: "А. П. Громов"),
        .init(id: "hist", name: "История", symbol: "building.columns", teacher: "И. С. Белов"),
        .init(id: "bio", name: "Биология", symbol: "leaf", teacher: "Т. Р. Фомина"),
        .init(id: "inf", name: "Информатика", symbol: "laptopcomputer", teacher: "Д. К. Лавров"),
        .init(id: "pe", name: "Физкультура", symbol: "figure.run", teacher: "С. В. Котов"),
    ]

    private static let timetable: [[String]] = [
        ["algebra", "rus", "eng", "phys", "hist", "pe"],
        ["geometry", "lit", "bio", "inf", "algebra", "eng"],
        ["rus", "algebra", "phys", "hist", "pe", "lit"],
        ["eng", "geometry", "inf", "bio", "rus", "algebra"],
        ["phys", "lit", "algebra", "eng", "hist", "inf"],
        ["bio", "geometry", "rus"],
    ]
    private static let slots: [(Int, Int)] = [(8, 30), (9, 25), (10, 30), (11, 25), (12, 25), (13, 20)]
    private static let rooms: [String: String] = [
        "algebra": "214", "geometry": "214", "rus": "108", "lit": "108", "eng": "302",
        "phys": "410", "hist": "205", "bio": "312", "inf": "401", "pe": "Спортзал",
    ]

    /// Appends one fresh grade that the next fetch reports as new (drives the notification test).
    static func injectGrade() {
        var list = injected()
        let subject = subjects.randomElement()!
        list.append(Grade(id: "g-new-\(UUID().uuidString)", subjectID: subject.id,
                          value: Bool.random() ? 5 : 4, weight: 1, kind: "Ответ у доски", date: Date()))
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: injectedKey)
        }
    }

    private static func injected() -> [Grade] {
        guard let data = UserDefaults.standard.data(forKey: injectedKey),
              let list = try? JSONDecoder().decode([Grade].self, from: data) else { return [] }
        return list
    }

    func fetchSnapshot() async throws -> DiarySnapshot {
        try await Task.sleep(nanoseconds: 350_000_000)
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "ru_RU")
        cal.firstWeekday = 2
        let now = Date()
        let today = cal.startOfDay(for: now)
        var rng = SplitMix64(state: 20260912)

        // Grades: 4–7 per subject over the last 60 days.
        let values = [2, 3, 3, 4, 4, 4, 5, 5, 5, 5]
        let kinds = [("Контрольная", 3), ("Самостоятельная", 2), ("Ответ у доски", 1), ("Домашняя работа", 1)]
        var grades: [Grade] = []
        for subject in Self.subjects {
            let count = Int.random(in: 4...7, using: &rng)
            for i in 0..<count {
                let daysAgo = Int.random(in: 0...60, using: &rng)
                let kind = kinds[Int.random(in: 0..<kinds.count, using: &rng)]
                let date = cal.date(byAdding: .day, value: -daysAgo, to: today)!.addingTimeInterval(10 * 3600)
                grades.append(Grade(id: "g-\(subject.id)-\(i)", subjectID: subject.id,
                                    value: values[Int.random(in: 0..<values.count, using: &rng)],
                                    weight: kind.1, kind: kind.0, date: date))
            }
        }
        grades.append(contentsOf: Self.injected())

        // Lessons for the current Mon–Sat week.
        let weekStart = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        var lessons: [Lesson] = []
        for (dayIndex, ids) in Self.timetable.enumerated() {
            guard let day = cal.date(byAdding: .day, value: dayIndex, to: weekStart) else { continue }
            let stamp = cal.dateComponents([.year, .month, .day], from: day)
            for (n, id) in ids.enumerated() {
                let (h, m) = Self.slots[n]
                guard let start = cal.date(bySettingHour: h, minute: m, second: 0, of: day) else { continue }
                lessons.append(Lesson(id: "l-\(stamp.year!)-\(stamp.month!)-\(stamp.day!)-\(n)", subjectID: id,
                                      number: n + 1, start: start, end: start.addingTimeInterval(45 * 60),
                                      room: Self.rooms[id] ?? "—"))
            }
        }

        let hw: [(String, String, Int)] = [
            ("algebra", "№ 412–416, повторить формулы сокращённого умножения", 1),
            ("rus", "Упр. 87, выучить правило", 1),
            ("eng", "Unit 5: слова и пересказ текста", 2),
            ("phys", "§ 23, вопросы после параграфа", 2),
            ("bio", "Прочитать § 14, составить схему", 3),
            ("lit", "Выучить отрывок наизусть", 3),
            ("hist", "Подготовить доклад о Петре I", 4),
            ("inf", "Три задачи на циклы (Python)", 5),
        ]
        let homework = hw.enumerated().map { i, item in
            Homework(id: "h-\(i)", subjectID: item.0, text: item.1,
                     due: cal.date(byAdding: .day, value: item.2, to: today)!)
        }

        return DiarySnapshot(
            student: Student(fullName: "Алексей Петров", firstName: "Алексей", className: "9 «Б»", school: "Школа № 1"),
            subjects: Self.subjects, grades: grades, lessons: lessons, homework: homework)
    }
}
