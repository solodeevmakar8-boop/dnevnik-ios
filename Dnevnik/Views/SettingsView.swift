// Swift 5.10 / iOS 17 — appearance customization, notifications, account
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore
    @State private var permissionDenied = false

    private let presets = ["#5B8CFF", "#7C5CFF", "#FF5C8A", "#FF8A3D", "#F5B700", "#2FBF71", "#16B8C4", "#8E8E93"]

    private var customColor: Binding<Color> {
        Binding(get: { theme.accent },
                set: { theme.settings.accentHex = $0.hexString })
    }

    private var notificationsBinding: Binding<Bool> {
        Binding(get: { app.notificationsEnabled },
                set: { on in
                    if on {
                        Task {
                            let ok = await app.enableNotifications()
                            permissionDenied = !ok
                        }
                    } else {
                        app.notificationsEnabled = false
                    }
                })
    }

    var body: some View {
        NavigationStack {
            Form {
                previewSection
                Section("Цвет") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 12)], spacing: 12) {
                        ForEach(presets, id: \.self) { hex in
                            Circle().fill(Color(hex: hex)).frame(width: 40, height: 40)
                                .overlay(Circle().strokeBorder(.white, lineWidth: theme.settings.accentHex.uppercased() == hex ? 3 : 0))
                                .shadow(color: Color(hex: hex).opacity(0.5), radius: 6, y: 3)
                                .onTapGesture { withAnimation(.snappy) { theme.settings.accentHex = hex } }
                        }
                    }
                    .padding(.vertical, 6)
                    ColorPicker("Свой цвет", selection: customColor, supportsOpacity: false)
                }
                Section("Оформление") {
                    Picker("Тема", selection: $theme.settings.appearance) {
                        ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Фон", selection: $theme.settings.background) {
                        ForEach(BackgroundStyle.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Карточки", selection: $theme.settings.cardStyle) {
                        ForEach(CardStyle.allCases) { Text($0.title).tag($0) }
                    }
                    VStack(alignment: .leading) {
                        Text("Скругление: \(Int(theme.settings.cornerRadius))")
                        Slider(value: $theme.settings.cornerRadius, in: 6...34, step: 1)
                    }
                    Picker("Шрифт", selection: $theme.settings.font) {
                        ForEach(FontChoice.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Цвета оценок", selection: $theme.settings.gradeScheme) {
                        ForEach(GradeScheme.allCases) { Text($0.title).tag($0) }
                    }
                }
                Section("Разделы") {
                    Toggle("Средний балл на главной", isOn: $theme.settings.showAverageOnHome)
                    Toggle("Вкладка «Задания»", isOn: $theme.settings.showHomeworkTab)
                    Button("Сбросить оформление", role: .destructive) {
                        withAnimation { theme.settings = ThemeSettings() }
                    }
                }
                Section {
                    Toggle("Уведомления о новых оценках", isOn: notificationsBinding)
                    if permissionDenied {
                        Text("Разрешите уведомления в Настройках iOS.").font(.footnote).foregroundStyle(.orange)
                    }
                    if app.session == .demo {
                        Button("Симулировать новую оценку") { Task { await app.simulateNewGrade() } }
                            .disabled(!app.notificationsEnabled)
                    }
                } header: {
                    Text("Уведомления")
                } footer: {
                    Text("Проверка идёт в фоне, когда iOS это разрешает (обычно раз в 15–60 минут и реже). Мгновенные push требуют сервера и платного аккаунта разработчика.")
                }
                Section("Аккаунт") {
                    if let s = app.snapshot {
                        LabeledContent("Ученик", value: s.student.fullName)
                        LabeledContent("Класс", value: s.student.className)
                    }
                    LabeledContent("Источник", value: app.session == .demo ? "Демо-данные" : "Дневник НН (edu.gounn.ru)")
                    if app.session == .gounn {
                        NavigationLink("Запись структуры") { GounnRecordScreen() }
                    }
                    Button("Выйти", role: .destructive) { app.signOut() }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("Вид")
        }
    }

    private var previewSection: some View {
        Section {
            HStack(spacing: 14) {
                SubjectIcon(symbol: "function")
                VStack(alignment: .leading, spacing: 6) {
                    Text("Алгебра").font(.body.weight(.semibold))
                    HStack(spacing: 6) { ForEach([5, 4, 3, 2], id: \.self) { GradeBadge(value: $0, size: 26) } }
                }
                Spacer()
                Text("4.25").font(.title3.weight(.bold).monospacedDigit())
            }
            .padding(14).card()
            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
        } header: {
            Text("Предпросмотр")
        }
    }
}
