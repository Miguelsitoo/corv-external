//
//  FeaturesView.swift — apartado 1: Features (antes «Function»)
//
import SwiftUI

struct FeatureItem: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let ready: Bool
}

struct FeaturesView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var inlineNote: String = "Aquí se irán agregando las funciones nuevas."

    /// Registro vacío a propósito: el operador añade funciones aquí y aparecen como filas.
    private let features: [FeatureItem] = [
        .init(id: "core.apply",    title: "Aplicar parche",     subtitle: "Escribe los cambios en el contenedor objetivo", icon: "arrow.down.doc.fill",    ready: true),
        .init(id: "core.restore",  title: "Restaurar originales", subtitle: "Devuelve cada archivo a su estado previo",      icon: "arrow.uturn.backward",   ready: true),
        .init(id: "skin.alok",     title: "Skin changer (Alok)", subtitle: "Reemplaza la ropa por defecto del personaje",    icon: "tshirt.fill",           ready: true),
        .init(id: "cfg.export",    title: "Exportar config",     subtitle: "Empaqueta los Preferences del app objetivo",     icon: "square.and.arrow.up",    ready: true),
        .init(id: "soon",          title: "Próximas funciones",  subtitle: "El módulo queda preparado para nuevas entradas", icon: "plus.circle.dashed",     ready: false)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gutter) {
                    header
                    ForEach(features) { f in row(f) }
                    CorvCard(title: "Notas", systemImage: "info.circle") {
                        Text(inlineNote)
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(Theme.gutter)
            }
            .background(Theme.surfaceAlt.ignoresSafeArea())
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        Image(systemName: "circle.hexagongrid.fill").foregroundStyle(Theme.ink)
                        Text("Corv External").font(Theme.titleFont).foregroundStyle(Theme.ink)
                    }
                }
            }
        }
    }

    private var header: some View {
        CorvCard(title: "Objetivo", systemImage: "app.badge") {
            VStack(alignment: .leading, spacing: 6) {
                Text(engine.selectedBundleID).font(Theme.headFont).foregroundStyle(Theme.ink)
                if let t = engine.target {
                    Text(t.dataURL.path)
                        .font(Theme.monoFont)
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(2)
                } else {
                    Text("sin contenedor visible — revisa Config")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
    }

    private func row(_ f: FeatureItem) -> some View {
        CorvCard {
            HStack(spacing: 12) {
                Image(systemName: f.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.title).font(Theme.headFont).foregroundStyle(Theme.ink)
                    Text(f.subtitle).font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: f.ready ? "checkmark.circle.fill" : "clock")
                    .foregroundStyle(f.ready ? Theme.ink : Theme.inkSoft)
            }
        }
    }
}
