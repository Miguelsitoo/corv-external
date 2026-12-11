//
//  WardrobeInjector.swift — escritura real en el contenedor del juego
//
//  Inject no dibuja nada: copia los bytes del bundle elegido sobre los bundles de la
//  misma ranura (mismo <gender>_<parte>, otra identidad), exactamente el mismo tipo de
//  operación que hace la app de referencia. Cada archivo tocado se respalda antes:
//
//      Documents/CorvExternal/Wardrobe/<id>/<n>-<archivo>.orig
//      Documents/CorvExternal/Wardrobe/<id>/index.json       -> ruta, respaldo, existía
//
//  Restablecer devuelve cada archivo a su estado original y borra los que se crearon.
//  Con esto el botón es reversible de verdad, no un texto en pantalla.
//
import Foundation

struct WardrobeInjection: Codable, Identifiable {
    struct Entry: Codable {
        var path: String        // relativa al contenedor
        var backup: String?     // nombre del respaldo dentro de la carpeta de la inyección
        var existed: Bool       // false = el archivo lo creamos nosotros (se borra al restaurar)
        var bytes: Int
    }

    var id: String
    var createdAt: Date
    var selection: [String: String]   // category -> identity
    var entries: [Entry]
}

final class WardrobeInjector {

    private let fm = FileManager.default
    private let root: URL
    private let indexURL: URL

    static let maxFileSize = 512 * 1024 * 1024

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let base = docs.appendingPathComponent("CorvExternal/Wardrobe", isDirectory: true)
        root = base
        indexURL = base.appendingPathComponent("index.json")
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    }

    // MARK: Historial

    func history() -> [WardrobeInjection] {
        guard let data = try? Data(contentsOf: indexURL) else { return [] }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return ((try? dec.decode([WardrobeInjection].self, from: data)) ?? [])
            .sorted { $0.createdAt > $1.createdAt }
    }

    private func saveHistory(_ list: [WardrobeInjection]) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try? enc.encode(list).write(to: indexURL, options: .atomic)
    }

    // MARK: Inject

    /// Escribe la combinación elegida. Devuelve cuántos archivos se tocaron.
    @discardableResult
    func inject(_ selection: [String: WardrobeItem],
                catalog: [WardrobeItem],
                container: AppContainer,
                log: (String) -> Void) throws -> Int {

        guard !selection.isEmpty else {
            throw PatchPackageError.badManifest("no hay ninguna prenda seleccionada")
        }

        let stamp = Self.stamp()
        let id = "\(stamp)-\(UUID().uuidString.prefix(6))"
        let folder = root.appendingPathComponent(id, isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        var entries: [WardrobeInjection.Entry] = []
        var written = 0

        for (_, item) in selection.sorted(by: { $0.key < $1.key }) {
            // Los bundles de la misma ranura son los candidatos a recibir los bytes.
            let siblings = catalog.filter {
                $0.gender == item.gender && $0.part == item.part && $0.id != item.id
            }
            guard !siblings.isEmpty else {
                log("\(item.part): \(item.shortID) es el único bundle de esa ranura, no hay a quién sustituir")
                continue
            }

            // origen por variante (slot / slot_n / overlay / overlay_n)
            var byVariant: [String: WardrobeAsset] = [:]
            for a in item.assets where byVariant[a.variant] == nil { byVariant[a.variant] = a }
            let fallback = byVariant["slot"] ?? item.assets.first

            // prioriza los bundles "por defecto" de la ranura; si no hay, todos
            let defaults = siblings.filter { WardrobeInjector.isDefault($0.identity) }
            let targets = defaults.isEmpty ? siblings : defaults

            for target in targets {
                for asset in target.assets {
                    guard let source = byVariant[asset.variant] ?? fallback else { continue }
                    let srcURL = container.dataURL.appendingPathComponent(source.path)
                    let dstURL = container.dataURL.appendingPathComponent(asset.path)

                    guard let payload = try? Data(contentsOf: srcURL) else { continue }
                    guard payload.count <= Self.maxFileSize else {
                        log("omitido \(asset.file) (supera el límite de tamaño)")
                        continue
                    }

                    let existed = fm.fileExists(atPath: dstURL.path)
                    var backupName: String? = nil
                    if existed {
                        let name = "\(entries.count)-\(dstURL.lastPathComponent.prefix(48)).orig"
                        let bURL = folder.appendingPathComponent(name)
                        if (try? fm.copyItem(at: dstURL, to: bURL)) != nil { backupName = name }
                    }

                    try fm.createDirectory(at: dstURL.deletingLastPathComponent(),
                                           withIntermediateDirectories: true)
                    try payload.write(to: dstURL, options: .atomic)
                    written += 1

                    entries.append(WardrobeInjection.Entry(path: asset.path,
                                                           backup: backupName,
                                                           existed: existed,
                                                           bytes: payload.count))
                    log("\(item.shortID) -> \(asset.file)  (\(payload.count) B)")
                }
            }
        }

        let record = WardrobeInjection(id: id,
                                       createdAt: Date(),
                                       selection: selection.mapValues { $0.identity },
                                       entries: entries)
        var list = history()
        list.insert(record, at: 0)
        saveHistory(list)

        // manifiesto legible dentro del propio contenedor del juego
        let manifest: [String: Any] = [
            "schema": 1,
            "injection": id,
            "createdAt": ISO8601DateFormatter().string(from: Date()),
            "target": container.bundleID,
            "selection": selection.mapValues { ["id": $0.identity, "name": $0.title, "part": $0.part] },
            "files": entries.map { ["path": $0.path, "bytes": $0.bytes] }
        ]
        if let data = try? JSONSerialization.data(withJSONObject: manifest,
                                                  options: [.prettyPrinted, .sortedKeys]) {
            let dest = container.dataURL
                .appendingPathComponent("Documents/CorvExternal", isDirectory: true)
                .appendingPathComponent("wardrobe.json")
            try? fm.createDirectory(at: dest.deletingLastPathComponent(),
                                    withIntermediateDirectories: true)
            try? data.write(to: dest, options: .atomic)
        }

        if entries.isEmpty {
            throw PatchPackageError.badManifest("no se pudo escribir ningún bundle de la selección")
        }
        return written
    }

    // MARK: Restablecer

    @discardableResult
    func restoreAll(container: AppContainer, log: (String) -> Void) throws -> Int {
        var restored = 0
        for injection in history() {
            let folder = root.appendingPathComponent(injection.id, isDirectory: true)
            for entry in injection.entries {
                let dst = container.dataURL.appendingPathComponent(entry.path)
                if let backup = entry.backup {
                    let src = folder.appendingPathComponent(backup)
                    guard fm.fileExists(atPath: src.path) else { continue }
                    try? fm.createDirectory(at: dst.deletingLastPathComponent(),
                                            withIntermediateDirectories: true)
                    try? fm.removeItem(at: dst)
                    if (try? fm.copyItem(at: src, to: dst)) != nil {
                        restored += 1
                        log("devuelto \(dst.lastPathComponent)")
                    }
                } else if !entry.existed {
                    try? fm.removeItem(at: dst)
                    restored += 1
                    log("borrado \(dst.lastPathComponent) (lo había creado Corv)")
                }
            }
            try? fm.removeItem(at: folder)
        }
        saveHistory([])
        return restored
    }

    // MARK: Utilidades

    static func isDefault(_ identity: String) -> Bool {
        let id = WardrobeItem.shortID(identity).lowercased()
        let keys = ["default", "def", "basic", "base", "naked", "empty", "none", "0_", "man_", "woman_"]
        for k in keys where id.contains(k) { return true }
        return false
    }

    private static func stamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }
}
