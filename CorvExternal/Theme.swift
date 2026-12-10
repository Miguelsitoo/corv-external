//
//  Theme.swift — paleta y tipografía de Corv External
//
import SwiftUI

enum Theme {
    // MARK: Colores
    /// Color principal: blanco.
    static let surface      = Color.white
    /// Fondo agrupado (blanco roto, un punto por debajo del blanco puro).
    static let surfaceAlt   = Color(red: 0.965, green: 0.965, blue: 0.972)
    /// Color secundario: negro cuervo (marca).
    static let ink          = Color(red: 0.043, green: 0.043, blue: 0.051)   // #0B0B0D
    /// Tinta atenuada para texto secundario.
    static let inkSoft      = Color(red: 0.376, green: 0.380, blue: 0.400)   // #606166
    /// Píldora de la pestaña activa (como la referencia: bloque oscuro).
    static let pill         = Color(red: 0.110, green: 0.110, blue: 0.118)   // #1C1C1E
    /// Líneas y separadores.
    static let hairline     = Color.black.opacity(0.08)
    /// Acento único: rojo cuervo, para estados «aplicado» y avisos.
    static let accent       = Color(red: 0.851, green: 0.114, blue: 0.180)   // #D91D2E

    // MARK: Métricas
    static let radius: CGFloat      = 16
    static let pillRadius: CGFloat  = 22
    static let gutter: CGFloat      = 16

    // MARK: Tipografía
    static let titleFont  = Font.system(size: 22, weight: .bold, design: .rounded)
    static let headFont   = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let bodyFont   = Font.system(size: 14, weight: .regular, design: .rounded)
    static let monoFont   = Font.system(size: 12, weight: .regular, design: .monospaced)
}

/// Tarjeta blanca con borde fino, usada en todas las secciones.
struct CorvCard<Content: View>: View {
    var title: String? = nil
    var systemImage: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(spacing: 8) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                    }
                    Text(title)
                        .font(Theme.headFont)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }
            }
            content
        }
        .padding(14)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }
}

/// Botón principal (blanco sobre tinta) y secundario (contorno).
struct CorvButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headFont)
            .padding(.vertical, 12)
            .padding(.horizontal, 18)
            .frame(maxWidth: kind == .primary ? .infinity : nil)
            .background(background(configuration.isPressed))
            .foregroundStyle(foreground)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(kind == .secondary ? Theme.hairline : .clear, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }

    private func background(_ pressed: Bool) -> Color {
        switch kind {
        case .primary:   return Theme.ink
        case .secondary: return Theme.surfaceAlt
        case .danger:    return Theme.accent
        }
    }
    private var foreground: Color {
        switch kind {
        case .primary:   return .white
        case .secondary: return Theme.ink
        case .danger:    return .white
        }
    }
}

/// Estado vacío consistente («Skins custom» mientras no haya paquetes).
struct CorvEmptyState: View {
    var systemImage: String
    var title: String
    var message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.ink)
                .padding(.bottom, 2)
            Text(title)
                .font(Theme.titleFont)
                .foregroundStyle(Theme.ink)
            Text(message)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(CorvButtonStyle(kind: .primary))
                    .padding(.top, 4)
                    .padding(.horizontal, 40)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.surfaceAlt.ignoresSafeArea())
    }
}
