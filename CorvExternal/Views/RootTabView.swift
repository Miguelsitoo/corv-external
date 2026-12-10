//
//  RootTabView.swift — 5 apartados del boceto menos «iOS 27» = 4 secciones
//  Pestaña activa = píldora oscura con icono+texto en blanco (idéntico al boceto).
//
import SwiftUI

enum Section: String, CaseIterable, Identifiable {
    case features      = "Features"
    case customSkins   = "Skins custom"
    case skins         = "Skins"
    case config        = "Config"

    var id: String { rawValue }

    /// Iconos modernos y representativos de cada apartado.
    var icon: String {
        switch self {
        case .features:    return "square.stack.3d.up.fill"    // stack de módulos
        case .customSkins: return "wand.and.stars"             // paquetes propios
        case .skins:       return "tshirt.fill"                // ropa
        case .config:      return "slider.horizontal.3"        // ajustes finos
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var section: Section = .features

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch section {
                case .features:    FeaturesView()
                case .customSkins: CustomSkinsView()
                case .skins:       SkinsView()
                case .config:      ConfigView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            tabBar
        }
        .background(Theme.surfaceAlt.ignoresSafeArea())
    }

    // MARK: - Barra de pestañas

    private var tabBar: some View {
        HStack(spacing: 6) {
            ForEach(Section.allCases) { item in
                Button {
                    // .snappy(duration:) es iOS 17+; el objetivo mínimo es iOS 16,
                    // así que se usa un spring equivalente disponible desde iOS 13.
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) { section = item }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: .semibold))
                        Text(item.rawValue)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(section == item ? Color.white : Theme.inkSoft)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 6)
                    .background(
                        Group {
                            if section == item {
                                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                                    .fill(Theme.pill)
                            }
                        }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(
            Theme.surface
                .overlay(Rectangle().fill(Theme.hairline).frame(height: 1), alignment: .top)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}
