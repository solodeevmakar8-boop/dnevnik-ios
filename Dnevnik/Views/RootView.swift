// Swift 5.10 / iOS 17 — root: login gate + tabs
import SwiftUI

struct RootView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore

    var body: some View {
        Group {
            if app.session == .signedOut { LoginView() } else { MainTabs() }
        }
        .preferredColorScheme(theme.settings.background == .amoled ? .dark : theme.settings.appearance.scheme)
        .fontDesign(theme.settings.font.design)
        .animation(.smooth, value: app.session)
    }
}

struct MainTabs: View {
    @EnvironmentObject var theme: ThemeStore

    var body: some View {
        TabView {
            HomeView().tabItem { Label("Сегодня", systemImage: "sun.max.fill") }
            ScheduleView().tabItem { Label("Расписание", systemImage: "calendar") }
            GradesView().tabItem { Label("Оценки", systemImage: "chart.bar.fill") }
            if theme.settings.showHomeworkTab {
                HomeworkView().tabItem { Label("Задания", systemImage: "checklist") }
            }
            SettingsView().tabItem { Label("Вид", systemImage: "paintpalette.fill") }
        }
    }
}
