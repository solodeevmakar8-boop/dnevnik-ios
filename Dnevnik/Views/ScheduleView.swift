// Swift 5.10 / iOS 17 — weekly timetable
import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore
    @State private var selected = Calendar.current.startOfDay(for: Date())

    private var weekDays: [Date] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        guard let start = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<6).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack(spacing: 8) {
                        ForEach(weekDays, id: \.self) { day in dayPill(day) }
                    }
                    if let snap = app.snapshot {
                        let lessons = snap.lessons
                            .filter { Calendar.current.isDate($0.start, inSameDayAs: selected) }
                            .sorted { $0.start < $1.start }
                        if lessons.isEmpty {
                            EmptyHint(symbol: "moon.stars", text: "В этот день уроков нет")
                        } else {
                            VStack(spacing: 0) {
                                ForEach(lessons) { LessonRow(lesson: $0, snap: snap) }
                            }
                            .card()
                        }
                    } else {
                        LoadingOrError()
                    }
                }
                .padding(.horizontal, 18).padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .refreshable { await app.refresh() }
            .navigationTitle("Расписание")
        }
    }

    private func dayPill(_ day: Date) -> some View {
        let isSelected = Calendar.current.isDate(day, inSameDayAs: selected)
        return Button {
            withAnimation(.snappy) { selected = day }
        } label: {
            VStack(spacing: 4) {
                Text(Fmt.dayShort.string(from: day).capitalized).font(.caption.weight(.medium))
                Text(day, format: .dateTime.day()).font(.headline.monospacedDigit())
            }
            .frame(maxWidth: .infinity).padding(.vertical, 10)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .background(isSelected ? AnyShapeStyle(theme.accent.gradient) : AnyShapeStyle(Color.clear),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .card()
        }
        .buttonStyle(.plain)
    }
}
