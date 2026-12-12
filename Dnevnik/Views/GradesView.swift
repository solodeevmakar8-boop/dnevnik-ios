// Swift 5.10 / iOS 17 — grades by subject + subject detail
import SwiftUI

struct GradesView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if let snap = app.snapshot {
                        ForEach(snap.subjects) { subject in
                            let grades = snap.grades.filter { $0.subjectID == subject.id }.sorted { $0.date > $1.date }
                            NavigationLink {
                                SubjectDetailView(subject: subject, grades: grades)
                            } label: {
                                row(subject, grades)
                            }
                            .buttonStyle(.plain)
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
            .navigationTitle("Оценки")
        }
    }

    private func row(_ subject: Subject, _ grades: [Grade]) -> some View {
        HStack(spacing: 14) {
            SubjectIcon(symbol: subject.symbol)
            VStack(alignment: .leading, spacing: 8) {
                Text(subject.name).font(.body.weight(.semibold))
                HStack(spacing: 6) {
                    ForEach(Array(grades.prefix(6))) { GradeBadge(value: $0.value, size: 26) }
                    if grades.isEmpty { Text("нет оценок").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatAverage(grades.weightedAverage)).font(.title3.weight(.bold).monospacedDigit())
                Text("средний").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(14).card()
    }
}

struct SubjectDetailView: View {
    @EnvironmentObject var theme: ThemeStore
    let subject: Subject
    let grades: [Grade]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    SubjectIcon(symbol: subject.symbol, size: 64)
                    Text(formatAverage(grades.weightedAverage)).font(.system(size: 52, weight: .bold, design: .rounded))
                    Text(subject.teacher).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 22).card()

                VStack(spacing: 0) {
                    ForEach(grades) { g in
                        HStack(spacing: 14) {
                            GradeBadge(value: g.value)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g.kind).font(.body.weight(.medium))
                                Text("\(Fmt.dayMonth.string(from: g.date)) · вес \(g.weight)")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                    }
                }
                .card()
            }
            .padding(.horizontal, 18).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(AppBackground())
        .navigationTitle(subject.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
