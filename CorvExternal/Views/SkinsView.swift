//
//  SkinsView.swift — apartado 3: Skins (skin changer para la ropa por defecto de Alok)
//
import SwiftUI

struct SkinsView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var filter: String = "Alok"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gutter) {
                    targetRow
                    if visibleSkins.isEmpty {
                        emptySkins
                    } else {
                        ForEach(visibleSkins) { skin in
                            skinCard(skin)
                        }
                    }
                    activeRow
                    howTo
                }
                .padding(Theme.gutter)
            }
            .background(Theme.surfaceAlt.ignoresSafeArea())
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Skins").font(Theme.titleFont).foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private var visibleSkins: [Skin] {
        engine.skins.filter { filter.isEmpty || $0.character.caseInsensitiveCompare(filter) == .orderedSame }
    }

    private var targetRow: some View {
        CorvCard(title: "Personaje", systemImage: "person.crop.circle") {
            HStack {
                Text("Alok · ropa por defecto").font(Theme.bodyFont).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(visibleSkins.count) skins").font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
            }
        }
    }

    private var emptySkins: some View {
        CorvCard(title: "Sin skins instaladas", systemImage: "shippingbox") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Coloca cada skin en:")
                    .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                Text("Documents/CorvExternal/Skins/<id>/\n  manifest.json\n  targets.txt\n  payload/…")
                    .font(Theme.monoFont).foregroundStyle(Theme.ink)
                Text("targets.txt lleva una ruta destino por línea (relativa al contenedor del juego), por ejemplo una ranura de armario:")
                    .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                Text("Documents/contentcache/Compulsory/ios/gameassetbundles/avatarassets/newmale/…/wardrobe_tops/slot/male_top_…_0_slot.…~3D")
                    .font(Theme.monoFont).foregroundStyle(Theme.ink)
            }
        }
    }

    private func skinCard(_ skin: Skin) -> some View {
        CorvCard {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.surfaceAlt)
                    .frame(width: 54, height: 54)
                    .overlay(Image(systemName: "tshirt.fill").foregroundStyle(Theme.ink))
                VStack(alignment: .leading, spacing: 3) {
                    Text(skin.name).font(Theme.headFont).foregroundStyle(Theme.ink)
                    Text("\(skin.character) · \(skin.slot) · \(skin.fileCount) archivos")
                        .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                    if !skin.notes.isEmpty {
                        Text(skin.notes).font(Theme.bodyFont).foregroundStyle(Theme.inkSoft).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                Button("Aplicar") { engine.apply(skin: skin) }
                    .buttonStyle(CorvButtonStyle(kind: .primary))
                Button("Restore originals") { engine.restoreAll() }
                    .buttonStyle(CorvButtonStyle(kind: .secondary))
            }
        }
    }

    private var activeRow: some View {
        CorvCard(title: "Aplicado ahora", systemImage: "checkmark.seal") {
            if engine.projects.filter({ $0.active }).isEmpty {
                Text("Nada aplicado.").font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
            } else {
                ForEach(engine.projects.filter { $0.active }) { p in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).font(Theme.headFont).foregroundStyle(Theme.ink)
                            Text("\(p.bundleID) · \(p.rulesApplied) reglas")
                                .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer()
                        Button("Restaurar") { engine.restore(project: p) }
                            .buttonStyle(CorvButtonStyle(kind: .secondary))
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var howTo: some View {
        CorvCard(title: "Cómo trabaja el skin changer", systemImage: "wrench.and.screwdriver") {
            Text("""
            Reemplaza los bundles de las ranuras de armario (wardrobe_*) que el juego usa para \
            la ropa por defecto del personaje y, si la skin lo pide, ajusta las tablas de ropa \
            (clothesrecipes, clothesrecipesbytes, clothesslotoverlays). Antes de escribir, cada \
            archivo original se copia a una instantánea: «Restore originals» los devuelve tal cual.
            """)
            .font(Theme.bodyFont)
            .foregroundStyle(Theme.inkSoft)
        }
    }
}
