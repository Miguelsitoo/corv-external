//
//  SkinsView.swift — apartado 3: Skins
//
//  Todo lo que se ve está conectado a algo real:
//    · el visor 3D usa la malla de alok.corvmesh (modelo original, no primitivas)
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
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    CorvScreenHeader(overline: "Corv External", title: "Skins",
                                     subtitle: "Armario real del contenedor") {
                        Button { store.refresh(container: engine.target, force: true) } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(Theme.surface))
                                .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    viewerCard
                    catalogStrip
                    categoryBar
                    searchBar
                    itemsPanel
                    selectionPanel
                    actionBar
                    statusLine
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(CorvScreenBackground())
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { store.refresh(container: engine.target) }
            .sheet(isPresented: $showLog) { WardrobeLogSheet(store: store) }
        }
    }

    // MARK: Visor 3D

    private var viewerCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.075, green: 0.078, blue: 0.105),
                                              Color(red: 0.035, green: 0.035, blue: 0.045)],
                                     startPoint: .top, endPoint: .bottom))

            RadialGradient(colors: [Color.white.opacity(0.13), Color.clear],
                           center: .init(x: 0.5, y: 0.30),
                           startRadius: 6, endRadius: 290)
                .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(RadialGradient(colors: [Theme.accent.opacity(0.16), Color.clear],
                                     center: .init(x: 0.5, y: 1.0),
                                     startRadius: 4, endRadius: 240))
                .allowsHitTesting(false)

            AlokSceneView(selection: store.selection)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))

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

            if !AlokModel.isReady {
                Text(AlokModel.describe)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Theme.accent.opacity(0.92))
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 46)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: 430)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 22, x: 0, y: 12)
    }

    private var badge: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("ALOK")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text(AlokModel.isReady ? "modelo original · alok.fbx" : "modelo no cargado")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(AlokModel.isReady ? Color.white.opacity(0.5) : Theme.accent)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.black.opacity(0.28))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private var counterBadge: some View {
        HStack(spacing: 5) {
            Image(systemName: "cube.fill")
                .font(.system(size: 9, weight: .semibold))
            Text("\(store.selectedCount)/7")
                .font(.system(size: 11, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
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
                        .foregroundStyle(Color.white.opacity(0.55))
                        .padding(.vertical, 6)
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
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                    }
                }
            }
        }
        .frame(height: 28)
    }

    // MARK: Resumen del catálogo

    private var catalogStrip: some View {
        let assets = store.catalog.reduce(0) { $0 + $1.assets.count }
        return HStack(spacing: 8) {
            catalogStat(value: "\(store.catalog.count)", label: "prendas", icon: "square.grid.2x2")
            catalogStat(value: "\(assets)", label: "archivos", icon: "doc.on.doc")
            catalogStat(value: "\(store.count(for: store.category))", label: store.category.title.lowercased(), icon: store.category.icon)
            Spacer(minLength: 0)
        }
    }

    private func catalogStat(value: String, label: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Text(label)
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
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
                        CorvChip(title: c.title, icon: c.icon, count: store.count(for: c), active: active)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
            .padding(.horizontal, 2)
        }
    }

    // MARK: Búsqueda

    private var searchBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
            TextField("Buscar por ID (idol54, blackdress, white…)", text: $store.search)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
            if !store.search.isEmpty {
                Button { store.search = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.inkFaint)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: Lista de prendas

    private var itemsPanel: some View {
        CorvCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(store.category.title)
                        .font(Theme.headFont)
                        .foregroundStyle(Theme.ink)
                    CorvBadge(text: "\(items.count)")
                    Spacer(minLength: 0)
                    if store.selected(for: store.category) != nil {
                        Button("Quitar") { store.clear(store.category) }
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                    }
                }

                if items.isEmpty {
                    emptyPanel
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            ForEach(items) { item in
                                itemCard(item)
                            }
                        }
                        .padding(.vertical, 2)
                        .padding(.horizontal, 2)
                    }
                    .frame(height: 138)
                }
            }
        }
    }

    private var emptyPanel: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(Theme.inkFaint)
            Text(emptyMessage)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyMessage: String {
        if store.catalog.isEmpty {
            if engine.kernelStatus?.isOK != true {
                return "El catálogo está vacío porque todavía no hay acceso al contenedor. En Settings pulsa «Ejecutar acceso» (bad_query / kernel) y vuelve a escanear."
            }
            return "El contenedor no expone ninguna carpeta avatarassets legible. Abre el juego, entra al armario para que descargue los bundles y vuelve a escanear."
        }
        if !store.search.isEmpty {
            return "Ningún ID coincide con «\(store.search)» en \(store.category.title)."
        }
        return "Esta instalación del juego no tiene bundles de \(store.category.title.lowercased()) sin empaquetar. Entra al juego, abre el armario y vuelve a escanear."
    }

    private func itemCard(_ item: WardrobeItem) -> some View {
        let selected = store.isSelected(item)
        return Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                store.select(item)
            }
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(LinearGradient(colors: [WardrobePalette.swiftUIColor(item.identity),
                                                      WardrobePalette.swiftAccent(item.identity)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: item.category.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .shadow(color: Color.black.opacity(0.25), radius: 3, x: 0, y: 1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.35), radius: 2)
                            .padding(6)
                    }
                }
                .frame(height: 66)

                Text(item.shortID)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(item.gender)
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkFaint)
                    Text("·")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                    Text("\(item.assets.count) arch.")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkFaint)
                }
                .lineLimit(1)
            }
            .padding(8)
            .frame(width: 112, height: 134, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .fill(selected ? Theme.surfaceSunken : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .stroke(selected ? Theme.ink : Theme.hairline, lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Selección

    private var selectionPanel: some View {
        CorvCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Selección")
                        .font(Theme.headFont)
                        .foregroundStyle(Theme.ink)
                    if !store.selection.isEmpty {
                        CorvBadge(text: "\(store.selectedCount)", filled: true)
                    }
                    Spacer()
                    if !store.selection.isEmpty {
                        Button("Vaciar") { store.clearAll() }
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.inkSoft)
                    }
                }

                if store.selection.isEmpty {
                    Text("Nada elegido. Toca una prenda: el modelo se recolorea al instante, sin reiniciar el apartado.")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(WardrobeCategory.allCases) { c in
                        if let item = store.selected(for: c) {
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: c.icon)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .frame(width: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(c.title) · \(item.shortID)")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(Theme.ink)
                                    Text(item.assets.first?.path ?? "sin ruta")
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(Theme.inkFaint)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Botones

    private var actionBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    store.inject(container: engine.target)
                } label: {
                    Label("Inject", systemImage: "arrow.down.circle.fill")
                }
                .buttonStyle(CorvButtonStyle(kind: .primary))
                .disabled(store.busy != nil || store.selection.isEmpty)
                .opacity(store.selection.isEmpty ? 0.45 : 1)

                Button {
                    store.restore(container: engine.target)
                } label: {
                    Label("Restablecer", systemImage: "arrow.uturn.backward.circle")
                }
                .buttonStyle(CorvButtonStyle(kind: .danger))
                .disabled(store.busy != nil)
            }

            if let busy = store.busy {
                HStack(spacing: 8) {
                    ProgressView().tint(Theme.ink).scaleEffect(0.85)
                    Text(busy)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }

    private var statusLine: some View {
        Button { showLog = true } label: {
            HStack(spacing: 9) {
                Circle()
                    .fill(store.catalog.isEmpty ? Theme.accent : Color(red: 0.20, green: 0.72, blue: 0.42))
                    .frame(width: 7, height: 7)
                Text(store.status)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Actividad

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
                        .listRowBackground(Theme.surface)
                } else {
                    ForEach(store.log, id: \.self) { line in
                        Text(line)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(Theme.ink)
                            .listRowBackground(Theme.surface)
                    }
                }
            }
            .listStyle(.plain)
            .background(Theme.surfaceAlt)
            .navigationTitle("Actividad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cerrar") { dismiss() }
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }
}
