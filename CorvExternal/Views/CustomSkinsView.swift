//
//  CustomSkinsView.swift — apartado 2: Skins custom (antes «Extras»). Vacío por ahora.
//
import SwiftUI
import UniformTypeIdentifiers

struct CustomSkinsView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var showingImporter = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                CorvEmptyState(systemImage: "wand.and.stars",
                               title: "Skins custom",
                               message: "Sin contenido todavía. Aquí entrarán tus paquetes propios: skins, texturas y overrides que no forman parte del catálogo base.",
                               actionTitle: "Importar paquete…",
                               action: { showingImporter = true })

                footer
            }
            .background(Theme.surfaceAlt.ignoresSafeArea())
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Skins custom").font(Theme.titleFont).foregroundStyle(Theme.ink)
                }
            }
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: [.data, .zip, .folder],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    for u in urls { engine.importPatch(from: u) }
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Formato de paquete")
                .font(Theme.headFont).foregroundStyle(Theme.ink)
            Text("""
            .corvpatch (ZIP)
              manifest.json   → id, name, targetBundleID, rules[…]
              payload/…       → archivos que se escriben

            Una regla puede ser replace, add, delete, plistSet, plistRemove o fileinfoDrop.
            """)
            .font(Theme.monoFont)
            .foregroundStyle(Theme.inkSoft)
        }
        .padding(Theme.gutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .overlay(Rectangle().fill(Theme.hairline).frame(height: 1), alignment: .top)
    }
}
