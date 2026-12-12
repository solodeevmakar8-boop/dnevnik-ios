// Swift 5.10 / iOS 17 — "Today" tab
import SwiftUI

struct HomeView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    if let snap = app.snapshot {
                        header(snap)
                        if theme.settings.showAverageOnHome { AverageCard(grades: snap.grades) }
                        todayCard(snap)
                        recentGrades(snap)
                        homeworkCard(snap)
                    } else {
                        LoadingOrError()
                    }
                }
                .padding(.horizontal, 18).padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(AppBackground())
            .refreshable { await app.refresh() }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func header(_ snap: DiarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Fmt.dayLong.string(from: Date()).capitalized).font(.subheadline).foregroundStyle(.secondary)
            Text("Привет, \(snap.student.firstName)").font(.system(size: 32, weight: .bold))
            Text("\(snap.student.className) · \(snap.student.school)").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
    }

    private func todayCard(_ snap: DiarySnapshot) -> some View {
        let lessons = snap.lessons.filter { Calendar.current.isDateInToday($0.start) }.sorted { $0.start < $1.start }
        return VStack(spacing: 10) {
            SectionTitle(text: "Уроки сегодня")
            if lessons.isEmpty {
                EmptyHint(symbol: "moon.stars", text: "Сегодня уроков нет")
            } else {
                VStack(spacing: 0) {
                    ForEach(lessons) { LessonRow(lesson: $0, snap: snap) }
                }
                .card()
            }
        }
    }

    private func recentGrades(_ snap: DiarySnapshot) -> some View {
        let recent = snap.grades.sorted { $0.date > $1.date }.prefix(8)
        return VStack(spacing: 10) {
            SectionTitle(text: "Последние оценки")
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Array(recent)) { g in
                        VStack(alignment: .leading, spacing: 10) {
                            GradeBadge(value: g.value, size: 40)
                            Text(snap.name(g.subjectID)).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text("\(g.kind) · \(Fmt.dayMonth.string(from: g.date))")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(width: 150, alignment: .leading).padding(14).card()
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func homeworkCard(_ snap: DiarySnapshot) -> some View {
        let upcoming = snap.homework.filter { !app.doneHomework.contains($0.id) }.sorted { $0.due < $1.due }.prefix(3)
        return VStack(spacing: 10) {
            SectionTitle(text: "Ближайшие задания")
            if upcoming.isEmpty {
                EmptyHint(symbol: "checkmark.seal", text: "Всё сделано")
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(upcoming)) { h in
                        HStack(alignment: .top, spacing: 12) {
                            SubjectIcon(symbol: snap.subject(h.subjectID)?.symbol ?? "book", size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(snap.name(h.subjectID)).font(.subheadline.weight(.semibold))
                                Text(h.text).font(.footnote).foregroundStyle(.secondary)
                                Text("до \(Fmt.dayMonth.string(from: h.due))").font(.caption2).foregroundStyle(theme.accent)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(16).card()
            }
        }
    }
}

struct AverageCard: View {
    @EnvironmentObject var theme: ThemeStore
    let grades: [Grade]

    var body: some View {
        let avg = grades.weightedAverage
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(theme.accent.opacity(0.18), lineWidth: 9)
                Circle().trim(from: 0, to: CGFloat((avg ?? 0) / 5))
                    .stroke(theme.accent.gradient, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(formatAverage(avg)).font(.system(size: 18, weight: .bold, design: .rounded))
            }
            .frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text("Средний балл").font(.headline)
                Text("по \(grades.count) оценкам, с учётом весов").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(18).card()
    }
}
