//
//  PatchPackage.swift — modelo y lectura de paquetes .corvpatch
//
//  Formato (ZIP con extensión .corvpatch):
//    manifest.json
//    payload/<archivos…>
//
//  manifest.json
//  {
//    "schema": 1,
//    "id": "alok-default-purple",
//    "name": "Alok — Purple Runner",
//    "author": "…",
//    "targetBundleID": "com.dts.freefireth",
//    "targetContainers": ["Data"],          // Data | Group
//    "category": "skin",                    // skin | config | feature
//    "requiresRestart": true,
//    "rules": [
//      { "op": "replace", "dest": "Documents/contentcache/…/optionalab_avatar_XX.…~3D",
//        "source": "payload/optionalab_avatar_XX.…~3D", "sha256": "…", "optional": false },
//      { "op": "plistSet", "dest": "Library/Preferences/com.dts.freefireth.plist",
//        "key": "WhitelistVersion", "valueType": "string", "value": "1.8.1" },
//      { "op": "delete", "dest": "Documents/contentcache/…/fileinfo" }
//    ]
//  }
//
import Foundation
import CryptoKit

enum PatchOp: String, Codable {
    case replace        // copia source -> dest (respalda el original)
    case add            // escribe source en dest (falla si ya existe, salvo force)
    case delete         // borra dest (respalda el original)
    case plistSet       // fija key=value en un plist destino
    case plistRemove    // elimina key de un plist destino
    case fileinfoDrop   // quita la línea <nombre>,… de un fileinfo (útil al reemplazar bundles)
}

struct PatchRule: Codable, Identifiable {
    var id: String { "\(op.rawValue):\(destination)" }
    let op: PatchOp
    let destination: String        // relativo al contenedor
    var source: String?            // ruta dentro del paquete (payload/…)
    var sha256: String?            // hash esperado del archivo fuente
    var optional: Bool = false
    // plist
    var key: String?
    var valueType: String?         // string | int | bool | data
    var value: String?
    var force: Bool = false
}

struct PatchPackage: Identifiable {
    let id: String
    let name: String
    let author: String
    let targetBundleID: String
    let category: String
    let requiresRestart: Bool
    let rules: [PatchRule]
    let archive: ZipReader

    static func load(from url: URL) throws -> PatchPackage {
        let zip = try ZipReader(url: url)
        let m = try zip.json(named: "manifest.json")

        func string(_ k: String, _ def: String = "") -> String { m[k] as? String ?? def }
        guard let rulesRaw = m["rules"] as? [[String: Any]] else {
            throw PatchPackageError.badManifest("falta 'rules'")
        }
        var rules: [PatchRule] = []
        for r in rulesRaw {
            guard let opRaw = r["op"] as? String, let op = PatchOp(rawValue: opRaw),
                  let dest = r["dest"] as? String else {
                throw PatchPackageError.badManifest("regla inválida: \(r)")
            }
            rules.append(PatchRule(op: op,
                                   destination: dest,
                                   source: r["source"] as? String,
                                   sha256: r["sha256"] as? String,
                                   optional: r["optional"] as? Bool ?? false,
                                   key: r["key"] as? String,
                                   valueType: r["valueType"] as? String,
                                   value: r["value"] as? String,
                                   force: r["force"] as? Bool ?? false))
        }
        let target = string("targetBundleID")
        guard !target.isEmpty else { throw PatchPackageError.badManifest("falta targetBundleID") }

        return PatchPackage(id: string("id", url.deletingPathExtension().lastPathComponent),
                            name: string("name", url.deletingPathExtension().lastPathComponent),
                            author: string("author", "—"),
                            targetBundleID: target,
                            category: string("category", "skin"),
                            requiresRestart: m["requiresRestart"] as? Bool ?? true,
                            rules: rules,
                            archive: zip)
    }
}

enum PatchPackageError: LocalizedError {
    case badManifest(String)
    case unsafePath(String)
    case sourceMissing(String)
    case hashMismatch(String)
    case alreadyApplied(String)
    case targetOccupied(String)

    var errorDescription: String? {
        switch self {
        case .badManifest(let s):   return "Manifiesto inválido: \(s)"
        case .unsafePath(let s):    return "Ruta insegura (fuera del contenedor): \(s)"
        case .sourceMissing(let s): return "Falta el archivo origen en el paquete: \(s)"
        case .hashMismatch(let s):  return "SHA-256 no coincide: \(s)"
        case .alreadyApplied(let s):return "Ya estaba aplicado: \(s)"
        case .targetOccupied(let s):return "El destino ya existe y la regla no lo permite: \(s)"
        }
    }
}

/// Proyecto aplicado en un dispositivo (para poder restaurar exactos).
struct AppliedProject: Codable, Identifiable {
    let id: String
    let packageID: String
    let name: String
    let bundleID: String
    let appliedAt: Date
    let snapshotID: String
    var rulesApplied: Int
    var active: Bool
}

extension Data {
    var sha256Hex: String { SHA256.hash(data: self).map { String(format: "%02x", $0) }.joined() }
}
