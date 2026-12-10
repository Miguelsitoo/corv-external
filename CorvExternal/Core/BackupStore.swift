//
//  BackupStore.swift — instantáneas por archivo (equivalente al Backup Center de 3106)
//
//  Cada operación de escritura guarda primero el original:
//    Documents/CorvExternal/Backups/<bundleID>/<yyyyMMdd-HHmmss>-<token>/
//        index.json           -> reglas con ruta original, sha256, tamaño, estado
//        <n>-<nombre>.orig    -> copia byte a byte del archivo original
//
import Foundation
import CryptoKit

struct BackupEntry: Codable, Identifiable, Hashable {
    var id: String { "\(destination)" }
    let destination: String        // ruta relativa al contenedor, p. ej. "Documents/contentcache/…"
    let originalFile: String       // nombre del archivo dentro de la instantánea
    let sha256: String
    let size: Int
    var restored: Bool = false
}

struct BackupSnapshot: Codable, Identifiable, Hashable {
    let id: String
    let bundleID: String
    let createdAt: Date
    let label: String
    var entries: [BackupEntry]

    var totalBytes: Int { entries.reduce(0) { $0 + $1.size } }
}

final class BackupStore {
    let root: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("CorvExternal/Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    private let iso = ISO8601DateFormatter()

    // MARK: Crear

    func beginSnapshot(bundleID: String, label: String) throws -> BackupSnapshot {
        let stamp = Self.stamp()
        let id = "\(stamp)-\(UUID().uuidString.prefix(6))"
        let snap = BackupSnapshot(id: id, bundleID: bundleID, createdAt: Date(), label: label, entries: [])
        try FileManager.default.createDirectory(at: folder(for: snap), withIntermediateDirectories: true)
        try writeIndex(snap)
        return snap
    }

    /// Copia el original antes de sobrescribirlo. Devuelve la instantánea actualizada.
    func stage(_ snapshot: BackupSnapshot, original: URL, destination: String) throws -> BackupSnapshot {
        var snap = snapshot
        let fm = FileManager.default
        let name = "\(snap.entries.count)-\(original.lastPathComponent.prefix(60)).orig"
        let dest = folder(for: snap).appendingPathComponent(name)
        let data = try Data(contentsOf: original)
        try data.write(to: dest, options: .atomic)
        snap.entries.append(BackupEntry(destination: destination,
                                        originalFile: name,
                                        sha256: Self.sha256(data),
                                        size: data.count))
        try writeIndex(snap)
        return snap
    }

    // MARK: Leer / restaurar

    func snapshots(bundleID: String? = nil) -> [BackupSnapshot] {
        let fm = FileManager.default
        guard let bundles = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return [] }
        var out: [BackupSnapshot] = []
        for b in bundles where b.hasDirectoryPath {
            if let filter = bundleID, b.lastPathComponent != filter { continue }
            guard let dirs = try? fm.contentsOfDirectory(at: b, includingPropertiesForKeys: nil) else { continue }
            for d in dirs {
                let idx = d.appendingPathComponent("index.json")
                if let data = try? Data(contentsOf: idx),
                   let snap = try? decoder.decode(BackupSnapshot.self, from: data) {
                    out.append(snap)
                }
            }
        }
        return out.sorted { $0.createdAt > $1.createdAt }
    }

    /// Restaura los archivos originales de una instantánea dentro del contenedor.
    /// Devuelve cuántos archivos volvieron.
    @discardableResult
    func restore(_ snapshot: BackupSnapshot, into container: AppContainer) throws -> Int {
        var snap = snapshot
        var count = 0
        for i in snap.entries.indices {
            let entry = snap.entries[i]
            let src = folder(for: snapshot).appendingPathComponent(entry.originalFile)
            let dst = container.dataURL.appendingPathComponent(entry.destination)
            guard FileManager.default.fileExists(atPath: src.path) else { continue }
            try FileManager.default.createDirectory(at: dst.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let data = try Data(contentsOf: src)
            try data.write(to: dst, options: .atomic)
            snap.entries[i].restored = true
            count += 1
        }
        try writeIndex(snap)
        return count
    }

    func delete(_ snapshot: BackupSnapshot) {
        try? FileManager.default.removeItem(at: folder(for: snapshot))
    }

    func storageUsage() -> Int {
        snapshots().reduce(0) { $0 + $1.totalBytes }
    }

    // MARK: Utilería

    private func folder(for snap: BackupSnapshot) -> URL {
        root.appendingPathComponent(snap.bundleID, isDirectory: true)
            .appendingPathComponent(snap.id, isDirectory: true)
    }

    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    private func writeIndex(_ snap: BackupSnapshot) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(snap).write(to: folder(for: snap).appendingPathComponent("index.json"), options: .atomic)
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func stamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }
}
