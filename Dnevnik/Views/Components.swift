// Swift 5.10 / iOS 17 — shared view pieces
import SwiftUI

struct GradeBadge: View {
    @EnvironmentObject var theme: ThemeStore
    let value: Int
    var size: CGFloat = 34

    var body: some View {
        Text("\(value)")
            .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(theme.gradeColor(value).gradient, in: Circle())
    }
}

struct SubjectIcon: View {
    @EnvironmentObject var theme: ThemeStore
    let symbol: String
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(theme.accent)
            .frame(width: size, height: size)
            .background(theme.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.title3.weight(.bold)).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EmptyHint: View {
    let symbol: String
    let text: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(.secondary)
            Text(text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 28).card()
    }
}

struct ErrorCard: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline).foregroundStyle(.orange)
            .frame(maxWidth: .infinity, alignment: .leading).padding(16).card()
    }
}

struct LessonRow: View {
    @EnvironmentObject var theme: ThemeStore
    let lesson: Lesson
    let snap: DiarySnapshot

    private var isNow: Bool { Date() >= lesson.start && Date() < lesson.end }

    var body: some View {
        HStack(spacing: 14) {
            Text("\(lesson.number)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(isNow ? Color.white : theme.accent)
                .frame(width: 32, height: 32)
                .background(isNow ? theme.accent : theme.accent.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(snap.name(lesson.subjectID)).font(.body.weight(.semibold))
                Text("\(Fmt.time.string(from: lesson.start))–\(Fmt.time.string(from: lesson.end))  ·  каб. \(lesson.room)")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if isNow { Text("идёт").font(.caption.weight(.bold)).foregroundStyle(theme.accent) }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }
}

struct LoadingOrError: View {
    @EnvironmentObject var app: AppModel
    var body: some View {
        if app.isLoading {
            ProgressView().frame(maxWidth: .infinity, minHeight: 320)
        } else if let e = app.errorText {
            ErrorCard(text: e)
        }
    }
}
