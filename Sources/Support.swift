import SwiftUI

/// Sprache umschalten: tr("Deutsch", "English"). Die Sprache steht in den Einstellungen.
func tr(_ de: String, _ en: String) -> String {
    UserDefaults.standard.string(forKey: "language") == "en" ? en : de
}

func tempString(_ c: Double?, f: Bool) -> String {
    guard let c else { return "–" }
    return f ? String(format: "%.0f °F", c * 9 / 5 + 32) : String(format: "%.0f °C", c)
}

/// Ruhiger Hintergrund mit weichem blauen und violetten Schimmer.
struct AppBackground: View {
    var body: some View {
        ZStack {
            Color(.systemBackground)
            RadialGradient(colors: [Color.blue.opacity(0.28), .clear],
                           center: UnitPoint(x: 0.5, y: 0.08), startRadius: 0, endRadius: 460)
            RadialGradient(colors: [Color.purple.opacity(0.16), .clear],
                           center: UnitPoint(x: 1.0, y: 1.0), startRadius: 0, endRadius: 420)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Leichte Glas-Karte. Bewusst OHNE Unschärfe-Material, damit Ziehen und Zoomen flüssig bleibt.
    func glassCard(corner: CGFloat = 18) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(LinearGradient(colors: [Color.primary.opacity(0.11), Color.primary.opacity(0.04)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous)
                .stroke(Color.primary.opacity(0.14), lineWidth: 1))
    }

    /// Weiches Einblenden von unten (für den Startbildschirm).
    func appear(_ on: Bool, delay: Double = 0) -> some View {
        self
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : 18)
            .animation(.spring(response: 0.6, dampingFraction: 0.82).delay(delay), value: on)
    }
}

/// Knopf, der beim Drücken leicht einfedert.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
