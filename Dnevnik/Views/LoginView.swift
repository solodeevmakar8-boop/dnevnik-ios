// Swift 5.10 / iOS 17 — login screen: Gosuslugi + demo mode
import SwiftUI

struct LoginView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var theme: ThemeStore
    @State private var showLogin = false

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "book.pages.fill")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 112, height: 112)
                    .background(theme.accent.gradient, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .shadow(color: theme.accent.opacity(0.45), radius: 24, y: 12)
                VStack(spacing: 8) {
                    Text("Дневник").font(.system(size: 38, weight: .bold))
                    Text("Оценки, расписание и задания — в вашем стиле")
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                Spacer()
                VStack(spacing: 12) {
                    Button {
                        showLogin = true
                    } label: {
                        HStack {
                            Text("Войти через Госуслуги").font(.headline)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .foregroundStyle(.white)
                        .background(theme.accent.gradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    Button { app.startDemo() } label: {
                        Text("Попробовать демо").font(.headline)
                            .frame(maxWidth: .infinity).padding(.vertical, 16)
                            .card()
                    }
                    .buttonStyle(.plain)

                    Text("Откроется edu.gounn.ru (дневник Нижегородской области): войди через Госуслуги.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showLogin) { GounnLoginSheet() }
    }
}
