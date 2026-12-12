// Swift 5.10 / iOS 17 — homework list with local completion state
import SwiftUI
import UIKit

struct HomeworkView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if let snap = app.snapshot {
                        ForEach(snap.homework.sorted { $0.due < $1.due }) { h in
                            row(h, snap)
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
            .navigationTitle("Задания")
        }
    }

    private func row(_ h: Homework, _ snap: DiarySnapshot) -> some View {
        let done = app.doneHomework.contains(h.id)
        return HStack(alignment: .top, spacing: 14) {
            Button {
                withAnimation(.snappy) {
                    if done { app.doneHomework.remove(h.id) } else { app.doneHomework.insert(h.id) }
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26)).foregroundStyle(done ? theme.accent : .secondary)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 4) {
                Text(snap.name(h.subjectID)).font(.body.weight(.semibold))
                Text(h.text).font(.subheadline).foregroundStyle(.secondary)
                Text("до \(Fmt.dayMonth.string(from: h.due))").font(.caption.weight(.medium)).foregroundStyle(theme.accent)
            }
            .strikethrough(done)
            Spacer(minLength: 0)
        }
        .padding(16).opacity(done ? 0.55 : 1).card()
    }
}
