//
//  WardrobeStore.swift — estado del apartado «Skins»
//
//  Une las tres piezas reales: catálogo escaneado del contenedor, selección por
//  categoría y motor de escritura (Inject / Restablecer).
//
import SwiftUI
import Combine

@MainActor
final class WardrobeStore: ObservableObject {

    @Published var catalog: [WardrobeItem] = []
    @Published var category: WardrobeCategory = .shirts
    @Published var search: String = ""
    /// Ranura (`part`) -> prenda elegida. Una selección por ranura: así no hay
    /// combinaciones incompatibles por construcción.
    @Published var selection: [String: WardrobeItem] = [:]
    @Published var busy: String? = nil
    @Published var status: String = "Sin escanear todavía"
    @Published var log: [String] = []

    private let injector = WardrobeInjector()
    private var scannedRoot: String = ""

    // MARK: Escaneo

    func refresh(container: AppContainer?, force: Bool = false) {
        guard let container else {
            catalog = []
            status = "Sin contenedor objetivo: revisa Settings"
            return
        }
        if busy != nil { return }

        let root = container.dataURL
        if !force, scannedRoot == root.path, !catalog.isEmpty {
            status = "\(catalog.count) prendas reales · \(catalog.reduce(0) { $0 + $1.assets.count }) archivos"
            return
        }

        busy = "Leyendo avatarassets…"
        let rootSnapshot = root
        Task.detached(priority: .userInitiated) {
            let report = WardrobeScanner.scan(containerRoot: rootSnapshot)
            let found = report.items
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.catalog = found
                self.scannedRoot = rootSnapshot.path
                self.busy = nil
                self.selection = self.selection.filter { _, item in
                    found.contains(where: { $0.id == item.id })
                }
                if found.isEmpty {
                    self.status = "El contenedor no tiene bundles de ropa legibles"
                    self.note("escaneo: 0 prendas · \(report.nodes) nodos · \(report.roots) raíces")
                } else {
                    self.status = report.summary
                    self.note("escaneo: \(report.summary) en \(rootSnapshot.lastPathComponent)")
                }
            }
        }
    }

    // MARK: Consultas

    func items(for category: WardrobeCategory) -> [WardrobeItem] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return catalog.filter { item in
            guard item.category == category else { return false }
            guard !q.isEmpty else { return true }
            return item.identity.lowercased().contains(q)
                || item.title.lowercased().contains(q)
                || item.part.lowercased().contains(q)
                || item.gender.lowercased().contains(q)
        }
    }

    func count(for category: WardrobeCategory) -> Int {
        catalog.reduce(0) { $0 + ($1.category == category ? 1 : 0) }
    }

    func selected(for category: WardrobeCategory) -> WardrobeItem? {
        for part in category.parts {
            if let hit = selection[part] { return hit }
        }
        return nil
    }

    func isSelected(_ item: WardrobeItem) -> Bool {
        selection[item.part]?.id == item.id
    }

    var selectedCount: Int { selection.count }

    // MARK: Selección

    func select(_ item: WardrobeItem) {
        if selection[item.part]?.id == item.id {
            selection.removeValue(forKey: item.part)
            note("\(item.part): \(item.shortID) quitado")
        } else {
            selection[item.part] = item
            note("\(item.part): \(item.shortID) elegido")
        }
    }

    func clear(_ category: WardrobeCategory) {
        for part in category.parts { selection.removeValue(forKey: part) }
    }

    func clearAll() {
        selection.removeAll()
        note("selección vaciada")
    }

    // MARK: Botones

    func inject(container: AppContainer?) {
        guard let container else {
            status = "Sin contenedor objetivo: revisa Settings"
            return
        }
        guard !selection.isEmpty else {
            status = "Elige al menos una prenda antes de inyectar"
            return
        }
        busy = "Inyectando \(selection.count) prendas…"
        do {
            let n = try injector.inject(selection, catalog: catalog, container: container) { [weak self] line in
                self?.note(line)
            }
            status = "Inject · \(n) archivos escritos en el contenedor"
            note("inject: \(n) archivos")
        } catch {
            status = "Inject falló: \(error.localizedDescription)"
            note("inject falló: \(error.localizedDescription)")
        }
        busy = nil
    }

    func restore(container: AppContainer?) {
        guard let container else {
            status = "Sin contenedor objetivo: revisa Settings"
            return
        }
        busy = "Restableciendo originales…"
        do {
            let n = try injector.restoreAll(container: container) { [weak self] line in
                self?.note(line)
            }
            status = n == 0
                ? "No había nada inyectado que restablecer"
                : "Restablecer · \(n) archivos devueltos"
            note("restore: \(n) archivos")
        } catch {
            status = "Restablecer falló: \(error.localizedDescription)"
            note("restore falló: \(error.localizedDescription)")
        }
        busy = nil
    }

    // MARK: Log

    func note(_ line: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        log.insert("[\(f.string(from: Date()))] \(line)", at: 0)
        if log.count > 200 { log.removeLast(log.count - 200) }
    }
}
