//
//  RootTabView.swift — las 4 secciones de Corv External
//
//  Features · Custom · Skins · Settings
//  Barra inferior flotante: la sección activa es una píldora oscura con icono y
//  etiqueta en blanco; el resto queda en tinta atenuada.
//
import SwiftUI

enum Section: String, CaseIterable, Identifiable {
    case features    = "Features"
    case custom      = "Custom"
    case skins       = "Skins"
    case settings    = "Settings"

    var id: String { rawValue }

    /// Iconos representativos (todos disponibles desde iOS 14 o antes).
    var icon: String {
        switch self {
        case .features: return "square.stack.3d.up.fill"
        case .custom:   return "wand.and.stars"
        case .skins:    return "tshirt.fill"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var section: Section = .features

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch section {
                case .features: FeaturesView()
                case .custom:   CustomSkinsView()
                case .skins:    SkinsView()
                case .settings: ConfigView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            tabBar
        }
        .background(CorvScreenBackground())
    }

    // MARK: - Barra de pestañas

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(Section.allCases) { item in
                let active = section == item
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        section = item
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .semibold))
                        if active {
                            Text(item.rawValue)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        }
                    }
                    .foregroundStyle(active ? Color.white : Theme.inkSoft)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        Capsule().fill(active ? Theme.pill : Color.clear)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(
            Capsule()
                .fill(Theme.surface)
                .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                .shadow(color: Color.black.opacity(0.08), radius: 18, x: 0, y: 8)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }
}
