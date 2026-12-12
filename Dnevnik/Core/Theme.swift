// Swift 5.10 / iOS 17 — user customization: accent, background, cards, fonts, grade colors
import SwiftUI
import UIKit

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self { case .system: return "Системная"; case .light: return "Светлая"; case .dark: return "Тёмная" }
    }
    var scheme: ColorScheme? {
        switch self { case .system: return nil; case .light: return .light; case .dark: return .dark }
    }
}

enum BackgroundStyle: String, Codable, CaseIterable, Identifiable {
    case aurora, gradient, solid, amoled
    var id: String { rawValue }
    var title: String {
        switch self { case .aurora: return "Аврора"; case .gradient: return "Градиент"; case .solid: return "Однотонный"; case .amoled: return "AMOLED" }
    }
}

enum CardStyle: String, Codable, CaseIterable, Identifiable {
    case glass, solid, outline
    var id: String { rawValue }
    var title: String {
        switch self { case .glass: return "Стекло"; case .solid: return "Сплошные"; case .outline: return "Контур" }
    }
}

enum GradeScheme: String, Codable, CaseIterable, Identifiable {
    case classic, monochrome, accent
    var id: String { rawValue }
    var title: String {
        switch self { case .classic: return "Классика"; case .monochrome: return "Монохром"; case .accent: return "Акцент" }
    }
}

enum FontChoice: String, Codable, CaseIterable, Identifiable {
    case rounded, standard, serif, mono
    var id: String { rawValue }
    var title: String {
        switch self { case .rounded: return "Скруглённый"; case .standard: return "Обычный"; case .serif: return "С засечками"; case .mono: return "Моно" }
    }
    var design: Font.Design {
        switch self { case .rounded: return .rounded; case .standard: return .default; case .serif: return .serif; case .mono: return .monospaced }
    }
}

struct ThemeSettings: Codable, Equatable {
    var accentHex = "#5B8CFF"
    var appearance = AppearanceMode.system
    var background = BackgroundStyle.aurora
    var cardStyle = CardStyle.glass
    var cornerRadius = 22.0
    var gradeScheme = GradeScheme.classic
    var font = FontChoice.rounded
    var showAverageOnHome = true
    var showHomeworkTab = true
}

@MainActor
final class ThemeStore: ObservableObject {
    @Published var settings: ThemeSettings { didSet { save() } }
    private let key = "theme.settings.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(ThemeSettings.self, from: data) {
            settings = saved
        } else {
            settings = ThemeSettings()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: key) }
    }

    var accent: Color { Color(hex: settings.accentHex) }

    func gradeColor(_ value: Int) -> Color {
        switch settings.gradeScheme {
        case .classic:
            switch value {
            case 5: return Color(hex: "#34C759")
            case 4: return Color(hex: "#8BC34A")
            case 3: return Color(hex: "#FF9F0A")
            default: return Color(hex: "#FF453A")
            }
        case .monochrome:
            return Color.gray.opacity(0.35 + 0.13 * Double(max(1, min(5, value))))
        case .accent:
            return accent.opacity(0.4 + 0.12 * Double(max(1, min(5, value))))
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255,
                  opacity: 1)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    func hueShifted(by delta: Double) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let shifted = (Double(h) + delta).truncatingRemainder(dividingBy: 1)
        return Color(hue: shifted < 0 ? shifted + 1 : shifted, saturation: Double(s), brightness: Double(b))
    }
}

struct CardModifier: ViewModifier {
    @EnvironmentObject var theme: ThemeStore

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.settings.cornerRadius, style: .continuous)
        switch theme.settings.cardStyle {
        case .glass:
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        case .solid:
            content.background(Color(.secondarySystemBackground), in: shape)
        case .outline:
            content.overlay(shape.strokeBorder(theme.accent.opacity(0.6), lineWidth: 1.5))
        }
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }
}

struct AppBackground: View {
    @EnvironmentObject var theme: ThemeStore
    @State private var drift = false

    var body: some View {
        ZStack {
            switch theme.settings.background {
            case .solid:
                Color(.systemBackground)
            case .amoled:
                Color.black
            case .gradient:
                LinearGradient(colors: [theme.accent.opacity(0.38), Color(.systemBackground)],
                               startPoint: .topLeading, endPoint: .bottom)
            case .aurora:
                Color(.systemBackground)
                Circle().fill(theme.accent.opacity(0.55)).frame(width: 340, height: 340)
                    .blur(radius: 90).offset(x: drift ? -90 : 90, y: drift ? -260 : -140)
                Circle().fill(theme.accent.hueShifted(by: 0.18).opacity(0.45)).frame(width: 300, height: 300)
                    .blur(radius: 90).offset(x: drift ? 110 : -80, y: drift ? 120 : 260)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true }
        }
    }
}
