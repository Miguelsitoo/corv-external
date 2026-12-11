//
//  SkinsView.swift — apartado 3: Skins
//
//  Todo lo que se ve está conectado a algo real:
//    · el visor 3D cambia con la selección (SceneKit, sin reiniciar)
//    · las 7 categorías salen del catálogo escaneado del contenedor del juego
//    · cada prenda muestra su ID real (idol54, blackdress26, nb1re_ct_white …)
//    · Inject escribe bytes en el contenedor y Restablecer los devuelve
//
import SwiftUI

struct SkinsView: View {
    @EnvironmentObject private var engine: AppEngine
    var body: some View { SkinsContent(store: engine.wardrobe, engine: engine) }
}

struct SkinsContent: View {

    @ObservedObject var store: WardrobeStore
    @ObservedObject var engine: AppEngine
    @State private var showLog = false

    private var items: [WardrobeItem] { store.items(for: store.category) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    viewerCard
                    categoryBar
                    searchBar
                    itemsPanel
                    selectedPanel
                    actionBar
                    statusLine
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 10)
            }
            .background(Theme.surfaceAlt.ignoresSafeArea())
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Skins").font(Theme.titleFont).foregroundStyle(Theme.ink)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        store.refresh(container: engine.target)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .onAppear { store.refresh(container: engine.target) }
            .sheet(isPresented: $showLog) {
                WardrobeLogSheet(store: store)
            }
        }
    }

    // MARK: Visor 3D

    private var viewerCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.055, green: 0.06, blue: 0.09),
                                              Color(red: 0.11, green: 0.11, blue: 0.15)],
                                     startPoint: .top, endPoint: .bottom))

            RadialGradient(colors: [Color.white.opacity(0.10), Color.clear],
                           center: .init(x: 0.5, y: 0.35),
                           startRadius: 8, endRadius: 260)
                .allowsHitTesting(false)

            AlokSceneView(selection: store.selection)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    badge
                    Spacer()
                    counterBadge
                }
                Spacer(minLength: 0)
                activeChips
            }
            .padding(14)
            .allowsHitTesting(false)
        }
        .frame(height: 400)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 18, x: 0, y: 10)
    }

    private var badge: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("ALOK")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("vista previa en vivo")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.55))
        }
    }

    private var counterBadge: some View {
        HStack(spacing: 5) {
            Image(systemName: "cube.fill")
                .font(.system(size: 10, weight: .semibold))
            Text("\(store.selectedCount)/7")
                .font(.system(size: 11, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.14)))
    }

    private var activeChips: some View {
        let chips: [(WardrobeCategory, String)] = WardrobeCategory.allCases.compactMap { c in
            guard let item = store.selected(for: c) else { return nil }
            return (c, item.shortID)
        }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                if chips.isEmpty {
                    Text("Sin prendas elegidas · toca una tarjeta")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.5))
                        .padding(.vertical, 5)
                } else {
                    ForEach(Array(chips.enumerated()), id: \.offset) { pair in
                        HStack(spacing: 4) {
                            Image(systemName: pair.element.0.icon)
                                .font(.system(size: 9, weight: .semibold))
                            Text(pair.element.1)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                    }
                }
            }
        }
        .frame(height: 26)
    }

    // MARK: Categorías

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(WardrobeCategory.allCases) { c in
                    let active = store.category == c
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
                            store.category = c
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: c.icon)
                                .font(.system(size: 16, weight: .semibold))
                            Text(c.title)
                                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                            Text("\(store.count(for: c))")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .opacity(0.7)
                        }
                        .foregroundStyle(active ? Color.white : Theme.inkSoft)
                        .frame(width: 66, height: 68)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(active ? Theme.pill : Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(active ? Color.clear : Theme.hairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: Búsqueda

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
            TextField("Buscar por ID (idol54, blackdress, white…)", text: $store.search)
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
            if !store.search.isEmpty {
                Button {
                    store.search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.inkSoft)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: Lista de prendas

    private var itemsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(store.category.title)
                    .font(Theme.headFont)
                    .foregroundStyle(Theme.ink)
                Text("\(items.count) disponibles")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                if store.selected(for: store.category) != nil {
                    Button("Quitar") { store.clear(store.category) }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.accent)
                }
            }

            if items.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "tray")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(Theme.inkSoft)
                    Text(emptyMessage)
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 10) {
                        ForEach(items) { item in
                            itemCard(item)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(height: 132)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private var emptyMessage: String {
        if store.catalog.isEmpty {
            return "El catálogo está vacío: el contenedor del juego no expone avatarassets. Comprueba en Config que la app esté instalada con acceso de fichero (TrollStore) y pulsa el botón de recargar."
        }
        if !store.search.isEmpty {
            return "Ningún ID coincide con «\(store.search)» en \(store.category.title)."
        }
        return "Esta instalación del juego no trae bundles de \(store.category.title.lowercased()) en cache. Free Fire los descarga desde el CDN: entra al juego, abre el armario y vuelve a escanear."
    }

    private func itemCard(_ item: WardrobeItem) -> some View {
        let selected = store.isSelected(item)
        return Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                store.select(item)
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: [WardrobePalette.swiftUIColor(item.identity),
                                                      WardrobePalette.swiftAccent(item.identity)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: item.category.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .shadow(color: Color.black.opacity(0.25), radius: 3, x: 0, y: 1)
                    if selected {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                                    .shadow(color: .black.opacity(0.3), radius: 2)
                            }
                            Spacer()
                        }
                        .padding(5)
                    }
                }
                .frame(height: 62)

                Text(item.shortID)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(item.gender)
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
            }
            .padding(7)
            .frame(width: 104, height: 128, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selected ? Theme.surfaceAlt : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(selected ? Theme.ink : Theme.hairline, lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Selección actual (con rutas reales)

    private var selectedPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Selección")
                    .font(Theme.headFont)
                    .foregroundStyle(Theme.ink)
                Spacer()
                if !store.selection.isEmpty {
                    Button("Vaciar") { store.clearAll() }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            if store.selection.isEmpty {
                Text("Nada elegido. Toca una prenda arriba: el modelo 3D se actualiza al instante.")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.inkSoft)
            } else {
                ForEach(WardrobeCategory.allCases) { c in
                    if let item = store.selected(for: c) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: c.icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 16)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(c.title) · \(item.shortID)")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Theme.ink)
                                Text(item.assets.first?.path ?? "sin ruta")
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(Theme.inkSoft)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: Botones

    private var actionBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    store.inject(container: engine.target)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.down.circle.fill")
                        Text("Inject")
                    }
                }
                .buttonStyle(CorvButtonStyle(kind: .primary))
                .disabled(store.busy != nil || store.selection.isEmpty)
                .opacity(store.selection.isEmpty ? 0.45 : 1)

                Button {
                    store.restore(container: engine.target)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.uturn.backward.circle")
                        Text("Restablecer")
                    }
                }
                .buttonStyle(CorvButtonStyle(kind: .danger))
                .disabled(store.busy != nil)
            }
            if let busy = store.busy {
                HStack(spacing: 8) {
                    ProgressView().tint(Theme.ink)
                    Text(busy)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                .padding(.top, 2)
            }
        }
    }

    private var statusLine: some View {
        Button {
            showLog = true
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(store.catalog.isEmpty ? Theme.accent : Color.green)
                    .frame(width: 7, height: 7)
                Text(store.status)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Registro del apartado

struct WardrobeLogSheet: View {
    @ObservedObject var store: WardrobeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if store.log.isEmpty {
                    Text("Sin actividad todavía.")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkSoft)
                } else {
                    ForEach(store.log, id: \.self) { line in
                        Text(line)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(Theme.ink)
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Actividad")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}
