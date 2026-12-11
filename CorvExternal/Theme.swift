//
//  Theme.swift — sistema de diseño de Corv External
//
//  Una sola fuente para color, espacio, radio, tipografía y componentes. Todas las
//  pantallas usan estos tokens: así el espaciado y la jerarquía no se improvisan en
//  cada vista.
//
//  Marca: blanco principal · #0B0B0D secundario · rojo #D91D2E único acento.
//
import SwiftUI

enum Theme {

    // MARK: Superficies y tinta

    /// Tarjeta principal (blanco puro).
    static let surface        = Color.white
    /// Fondo de pantalla (blanco roto).
    static let surfaceAlt     = Color(red: 0.957, green: 0.957, blue: 0.967)
    /// Fondo hundido para inputs y zonas internas.
    static let surfaceSunken  = Color(red: 0.937, green: 0.937, blue: 0.949)
    /// Tinta: negro cuervo de marca.
    static let ink            = Color(red: 0.043, green: 0.043, blue: 0.051)   // #0B0B0D
    /// Texto secundario.
    static let inkSoft        = Color(red: 0.373, green: 0.376, blue: 0.400)
    /// Texto terciario / placeholders.
    static let inkFaint       = Color(red: 0.600, green: 0.604, blue: 0.635)
    /// Acento único.
    static let accent         = Color(red: 0.851, green: 0.114, blue: 0.180)   // #D91D2E
    /// Acento al 10 % para fondos suaves.
    static let accentSoft     = Color(red: 0.851, green: 0.114, blue: 0.180).opacity(0.10)
    /// Píldora activa (bloque oscuro).
    static let pill           = Color(red: 0.078, green: 0.078, blue: 0.090)
    /// Líneas finas.
    static let hairline       = Color.black.opacity(0.07)
    static let hairlineStrong = Color.black.opacity(0.13)

    // MARK: Métricas

    static let radius: CGFloat      = 20
    static let radiusSmall: CGFloat = 14
    static let radiusTiny: CGFloat  = 10
    static let pillRadius: CGFloat  = 26
    static let gutter: CGFloat      = 18
    static let cardPadding: CGFloat = 16
    static let touch: CGFloat       = 44

    // MARK: Tipografía

    static let displayFont = Font.system(size: 29, weight: .heavy, design: .rounded)
    static let titleFont   = Font.system(size: 20, weight: .bold, design: .rounded)
    static let headFont    = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let bodyFont    = Font.system(size: 13.5, weight: .regular, design: .rounded)
    static let captionFont = Font.system(size: 11.5, weight: .medium, design: .rounded)
    static let overlineFont = Font.system(size: 10.5, weight: .heavy, design: .rounded)
    static let monoFont    = Font.system(size: 11.5, weight: .regular, design: .monospaced)
    static let numberFont  = Font.system(size: 21, weight: .heavy, design: .rounded)
}

// MARK: - Tarjeta

/// Tarjeta blanca con borde fino y sombra muy baja, usada en todas las secciones.
struct CorvCard<Content: View>: View {
    var title: String? = nil
    var systemImage: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(alignment: .center, spacing: 9) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 26, height: 26)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.surfaceSunken)
                            )
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(Theme.headFont)
                            .foregroundStyle(Theme.ink)
                        if let subtitle {
                            Text(subtitle)
                                .font(Theme.captionFont)
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            content
        }
        .padding(Theme.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.045), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Encabezado de sección

/// Rótulo en mayúsculas con tracking que ordena la pantalla por bloques.
struct CorvSectionHeader: View {
    var text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text.uppercased())
                .font(Theme.overlineFont)
                .tracking(1.4)
                .foregroundStyle(Theme.inkFaint)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }
}

// MARK: - Fila

/// Fila uniforme: baldosa de icono + título/subtítulo + accesorio.
struct CorvRow<Trailing: View>: View {
    var icon: String
    var title: String
    var subtitle: String? = nil
    var tint: Color = Theme.ink
    var badge: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(tint == Theme.accent ? Theme.accentSoft : Theme.surfaceSunken)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(Theme.headFont)
                        .foregroundStyle(Theme.ink)
                    if let badge {
                        Text(badge)
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Theme.accentSoft))
                    }
                }
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            trailing
        }
        .padding(.vertical, 2)
    }
}

extension CorvRow where Trailing == EmptyView {
    init(icon: String, title: String, subtitle: String? = nil,
         tint: Color = Theme.ink, badge: String? = nil) {
        self.init(icon: icon, title: title, subtitle: subtitle,
                  tint: tint, badge: badge) { EmptyView() }
    }
}

// MARK: - Botones

/// Botón principal (tinta), secundario (contorno), peligro (acento) y suave.
struct CorvButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger, soft }
    var kind: Kind = .primary
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12.5 : 14, weight: .semibold, design: .rounded))
            .lineLimit(1)
            .padding(.vertical, compact ? 9 : 13)
            .padding(.horizontal, compact ? 14 : 18)
            .frame(maxWidth: kind == .primary ? .infinity : nil)
            .background(
                Capsule().fill(background)
            )
            .foregroundStyle(foreground)
            .overlay(
                Capsule().stroke(kind == .secondary ? Theme.hairlineStrong : .clear, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var background: Color {
        switch kind {
        case .primary:   return Theme.ink
        case .secondary: return Theme.surface
        case .danger:    return Theme.accent
        case .soft:      return Theme.accentSoft
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary, .danger: return .white
        case .secondary, .soft: return Theme.ink
        }
    }
}

// MARK: - Piezas sueltas

/// Contador compacto («12 prendas»).
struct CorvBadge: View {
    var text: String
    var filled: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .foregroundStyle(filled ? .white : Theme.inkSoft)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(filled ? Theme.ink : Theme.surfaceSunken))
    }
}

/// Métrica grande con etiqueta, para resúmenes.
struct CorvStat: View {
    var value: String
    var label: String
    var tint: Color = Theme.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(Theme.numberFont)
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Chip seleccionable (categorías, filtros).
struct CorvChip: View {
    var title: String
    var icon: String? = nil
    var count: Int? = nil
    var active: Bool

    var body: some View {
        HStack(spacing: 6) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .lineLimit(1)
            if let count {
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .opacity(0.65)
            }
        }
        .foregroundStyle(active ? Color.white : Theme.ink)
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background(Capsule().fill(active ? Theme.pill : Theme.surface))
        .overlay(Capsule().stroke(active ? .clear : Theme.hairline, lineWidth: 1))
    }
}

/// Estado vacío consistente.
struct CorvEmptyState: View {
    var systemImage: String
    var title: String
    var message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 68, height: 68)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Theme.hairline, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 5)
                .padding(.bottom, 4)
            Text(title)
                .font(Theme.titleFont)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(CorvButtonStyle(kind: .primary))
                    .padding(.top, 6)
                    .padding(.horizontal, 44)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.surfaceAlt.ignoresSafeArea())
    }
}

/// Encabezado de pantalla: marca, título y acción opcional.
struct CorvScreenHeader<Action: View>: View {
    var overline: String
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var action: Action

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(overline.uppercased())
                    .font(Theme.overlineFont)
                    .tracking(1.6)
                    .foregroundStyle(Theme.inkFaint)
                Text(title)
                    .font(Theme.displayFont)
                    .foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            Spacer(minLength: 0)
            action
        }
        .padding(.horizontal, 4)
    }
}

extension CorvScreenHeader where Action == EmptyView {
    init(overline: String, title: String, subtitle: String? = nil) {
        self.init(overline: overline, title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Fondo común de todas las pantallas.
struct CorvScreenBackground: View {
    var body: some View {
        ZStack {
            Theme.surfaceAlt
            LinearGradient(colors: [Color.white.opacity(0.85), Color.clear],
                           startPoint: .top, endPoint: .center)
        }
        .ignoresSafeArea()
    }
}
