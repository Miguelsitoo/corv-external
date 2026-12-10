//
//  SkinCatalog.swift — catálogo de skins y conversión a paquete de parche
//
//  Una skin vive como carpeta o paquete en Documents/CorvExternal/Skins/<id>/ con
//      manifest.json   → { id, name, author, character, slot, notes }
//      payload/…       → los bundles/tramas/texturas que reemplazan al original
//      targets.txt     → una ruta destino (relativa al contenedor) por línea
//
//  El «skin changer» de Alok funciona reemplazando los bundles de sus ranuras de armario
//  (wardrobe_*) y, si la skin lo pide, ajustando las tablas de configuración de ropa:
//      Documents/contentcache/Compulsory/ios/gameassetbundles/config/clothesrecipes.…~3D
//      Documents/contentcache/Compulsory/ios/gameassetbundles/config/clothesrecipesbytes.…~3D
//      Documents/contentcache/Compulsory/ios/gameassetbundles/config/clothesslotoverlays.…~3D
//  y las ranuras concretas bajo
//      Documents/contentcache/**/avatarassets/**/wardrobe_<slot>/**/slot/<nombre>_<n>_slot.…~3D
//
import Foundation

struct Skin: Identifiable, Hashable {
    let id: String
    let name: String
    let author: String
    let character: String      // p. ej. "Alok"
    let slot: String           // top | bottom | shoes | hair | face | accessory | …
    let folder: URL
    let fileCount: Int
    let notes: String
}

final class SkinCatalog {

    private let fm = FileManager.default
    private let docs: URL
    private let skinsRoot: URL
    private let packagesRoot: URL

    init() {
        docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        skinsRoot = docs.appendingPathComponent("CorvExternal/Skins", isDirectory: true)
        packagesRoot = docs.appendingPathComponent("CorvExternal/Packages", isDirectory: true)
        try? fm.createDirectory(at: skinsRoot, withIntermediateDirectories: true)
        try? fm.createDirectory(at: packagesRoot, withIntermediateDirectories: true)
    }

    // MARK: Catálogo de skins instaladas

    func installedSkins() -> [Skin] {
        guard let dirs = try? fm.contentsOfDirectory(at: skinsRoot, includingPropertiesForKeys: nil) else { return [] }
        return dirs.compactMap { dir in
            let manifest = dir.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifest),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            let count = (try? fm.contentsOfDirectory(at: dir.appendingPathComponent("payload"),
                                                     includingPropertiesForKeys: nil).count) ?? 0
            return Skin(id: obj["id"] as? String ?? dir.lastPathComponent,
                        name: obj["name"] as? String ?? dir.lastPathComponent,
                        author: obj["author"] as? String ?? "—",
                        character: obj["character"] as? String ?? "Alok",
                        slot: obj["slot"] as? String ?? "top",
                        folder: dir,
                        fileCount: count,
                        notes: obj["notes"] as? String ?? "")
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: Paquetes importados

    func installedPackages() -> [PatchPackage] {
        guard let files = try? fm.contentsOfDirectory(at: packagesRoot, includingPropertiesForKeys: nil) else { return [] }
        return files
            .filter { ["corvpatch", "zip"].contains($0.pathExtension.lowercased()) }
            .compactMap { try? PatchPackage.load(from: $0) }
    }

    @discardableResult
    func store(pkg: PatchPackage, originalURL: URL) -> URL {
        let dst = packagesRoot.appendingPathComponent(originalURL.lastPathComponent)
        if originalURL != dst { try? fm.removeItem(at: dst); try? fm.copyItem(at: originalURL, to: dst) }
        return dst
    }

    // MARK: Skin → paquete

    /// Construye un PatchPackage en memoria desde una skin instalada.
    func package(for skin: Skin, targetBundleID: String) throws -> PatchPackage {
        let targetsFile = skin.folder.appendingPathComponent("targets.txt")
        guard let raw = try? String(contentsOf: targetsFile, encoding: .utf8) else {
            throw PatchPackageError.badManifest("la skin \(skin.name) no tiene targets.txt")
        }
        let destinations = raw.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }

        let payloadDir = skin.folder.appendingPathComponent("payload", isDirectory: true)
        let payloadFiles = (try? fm.contentsOfDirectory(at: payloadDir, includingPropertiesForKeys: nil)) ?? []

        var rules: [PatchRule] = []
        for (i, dest) in destinations.enumerated() {
            // empareja por orden: destino i ← payload[i] (si hay menos payload que destinos,
            // se usa el mismo nombre de archivo que el destino dentro de payload/)
            let src: URL?
            if i < payloadFiles.count {
                src = payloadFiles[i]
            } else {
                let want = (dest as NSString).lastPathComponent
                src = payloadFiles.first(where: { $0.lastPathComponent == want })
            }
            guard let src else { continue }
            rules.append(PatchRule(op: .replace,
                                   destination: dest,
                                   source: "payload/\(src.lastPathComponent)",
                                   sha256: nil,
                                   optional: false,
                                   key: nil, valueType: nil, value: nil, force: true))
        }
        // tras reemplazar bundles, quita sus líneas de fileinfo para que el verificador
        // del juego no marque el archivo cambiado
        for dest in destinations {
            let name = ((dest as NSString).lastPathComponent as NSString).deletingPathExtension
            let base = name.split(separator: ".").first.map(String.init) ?? name
            rules.append(PatchRule(op: .fileinfoDrop,
                                   destination: "Documents/contentcache/Compulsory/ios/fileinfo",
                                   source: nil, sha256: nil, optional: true,
                                   key: base, valueType: nil, value: base, force: false))
        }
        guard !rules.isEmpty else { throw PatchPackageError.badManifest("no hay reglas que aplicar") }

        let manifest: [String: Any] = [
            "schema": 1,
            "id": skin.id,
            "name": skin.name,
            "author": skin.author,
            "targetBundleID": targetBundleID,
            "category": "skin",
            "requiresRestart": true,
            "rules": rules.map { r -> [String: Any] in
                var d: [String: Any] = ["op": r.op.rawValue, "dest": r.destination]
                if let s = r.source { d["source"] = s }
                if let k = r.key { d["key"] = k }
                if let v = r.value { d["value"] = v }
                d["optional"] = r.optional
                d["force"] = r.force
                return d
            }
        ]

        // El paquete tiene que ser un ZIP de verdad (PatchPackage lee el payload del archivo),
        // así que se materializa con ZipWriter y recién ahí se carga.
        var entries: [(name: String, data: Data)] = []
        for f in payloadFiles {
            entries.append(("payload/\(f.lastPathComponent)", try Data(contentsOf: f)))
        }
        let tmp = packagesRoot.appendingPathComponent("\(skin.id)-built.corvpatch")
        try? fm.removeItem(at: tmp)
        try ZipWriter.write(manifest: manifest, entries: entries, to: tmp)
        return try PatchPackage.load(from: tmp)
    }
}
