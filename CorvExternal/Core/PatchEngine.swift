//
//  PatchEngine.swift — Apply / Restore originals (mismo comportamiento que la referencia)
//
//  Apply:
//   1. resuelve el contenedor del bundle id objetivo (ContainerLocator)
//   2. valida todas las rutas (sin «..», sin symlinks fuera del contenedor, límite de tamaño)
//   3. abre una instantánea en BackupStore y copia cada original ANTES de tocarlo
//   4. escribe: replace/add/delete/plistSet/plistRemove/fileinfoDrop
//   5. registra el proyecto aplicado (AppliedProject) para poder restaurar exactos
//
//  Restore originals:
//   1. toma la instantánea del proyecto y devuelve cada archivo a su estado original
//   2. marca el proyecto como inactivo
//
import Foundation
import CryptoKit

@MainActor
final class PatchEngine {
    private let locator = ContainerLocator()
    private let backups = BackupStore()
    private let projectsURL: URL
    private(set) var projects: [AppliedProject] = []

    static let maxFileSize = 512 * 1024 * 1024      // límite por archivo (como la referencia)

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("CorvExternal/Projects", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        projectsURL = dir.appendingPathComponent("applied.json")
        loadProjects()
    }

    // MARK: Apply

    @discardableResult
    func apply(_ pkg: PatchPackage, bundleID: String? = nil, hint: String? = nil,
               log: (String) -> Void) throws -> AppliedProject {
        let target = bundleID ?? pkg.targetBundleID
        let container = try locator.container(for: target, hint: hint)
        log("objetivo: \(container.displayName)  [\(container.bundleID)]")
        log("contenedor: \(container.dataURL.path)")

        // 1) validación previa de todas las reglas
        for rule in pkg.rules {
            let dst = try safeURL(rule.destination, in: container)
            if rule.op == .add, FileManager.default.fileExists(atPath: dst.path), !rule.force {
                throw PatchPackageError.targetOccupied(rule.destination)
            }
            if let src = rule.source, pkg.archive.entry(named: src) == nil, !rule.optional {
                throw PatchPackageError.sourceMissing(src)
            }
            log("ok  \(rule.op.rawValue)  \(rule.destination)")
        }

        // 2) instantánea y escritura
        var snap = try backups.beginSnapshot(bundleID: container.bundleID, label: pkg.name)
        var applied = 0

        for rule in pkg.rules {
            let dst = try safeURL(rule.destination, in: container)
            let exists = FileManager.default.fileExists(atPath: dst.path)
            if exists, rule.op != .add || rule.force {
                snap = try backups.stage(snap, original: dst, destination: rule.destination)
            }
            try FileManager.default.createDirectory(at: dst.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            switch rule.op {
            case .replace, .add:
                guard let src = rule.source, let entry = pkg.archive.entry(named: src) else {
                    if rule.optional { continue }
                    throw PatchPackageError.sourceMissing(rule.source ?? "?")
                }
                let payload = try pkg.archive.read(entry)
                if let expected = rule.sha256, payload.sha256Hex.lowercased() != expected.lowercased() {
                    throw PatchPackageError.hashMismatch("\(src) — esperado \(expected)")
                }
                guard payload.count <= Self.maxFileSize else {
                    throw PatchPackageError.badManifest("archivo demasiado grande: \(src)")
                }
                try payload.write(to: dst, options: .atomic)
                log("escrito \(rule.destination)  (\(payload.count) B, sha256 \(payload.sha256Hex.prefix(12))…)")

            case .delete:
                try? FileManager.default.removeItem(at: dst)
                log("borrado \(rule.destination)")

            case .plistSet, .plistRemove:
                try mutatePlist(dst, rule: rule, log: log)

            case .fileinfoDrop:
                // El fileinfo puede no estar en esta compilación del juego o vivir en otra
                // ruta: si la regla es optional, se omite en vez de tumbar todo el Apply.
                if rule.optional, !FileManager.default.fileExists(atPath: dst.path) {
                    log("fileinfoDrop omitido (no existe \(rule.destination))")
                } else {
                    try dropFromFileinfo(dst, bundleName: rule.value ?? rule.key ?? "", log: log)
                }
            }
            applied += 1
        }

        let project = AppliedProject(id: UUID().uuidString,
                                     packageID: pkg.id,
                                     name: pkg.name,
                                     bundleID: container.bundleID,
                                     appliedAt: Date(),
                                     snapshotID: snap.id,
                                     rulesApplied: applied,
                                     active: true)
        projects.append(project)
        saveProjects()
        log("aplicado: \(applied) reglas. instantánea \(snap.id)")
        return project
    }

    // MARK: Restore originals

    @discardableResult
    func restore(project: AppliedProject, hint: String? = nil,
                 log: (String) -> Void) throws -> Int {
        let container = try locator.container(for: project.bundleID, hint: hint)
        guard let snap = backups.snapshots(bundleID: project.bundleID).first(where: { $0.id == project.snapshotID }) else {
            throw PatchPackageError.badManifest("no encuentro la instantánea \(project.snapshotID)")
        }
        let n = try backups.restore(snap, into: container)
        if let i = projects.firstIndex(where: { $0.id == project.id }) {
            projects[i].active = false
            saveProjects()
        }
        log("restaurados \(n) archivos de \(project.name)")
        return n
    }

    func restoreAll(log: (String) -> Void) throws {
        for p in projects where p.active { try restore(project: p, log: log) }
    }

    // MARK: Utilidades

    /// Comprueba que la ruta relativa se queda dentro del contenedor y no usa enlaces raros.
    private func safeURL(_ relative: String, in container: AppContainer) throws -> URL {
        let clean = relative.replacingOccurrences(of: "\\", with: "/")
        if clean.hasPrefix("/") || clean.contains("..") { throw PatchPackageError.unsafePath(relative) }
        let url = container.dataURL.appendingPathComponent(clean)
        let root = container.dataURL.standardizedFileURL.path
        guard url.standardizedFileURL.path.hasPrefix(root) else { throw PatchPackageError.unsafePath(relative) }
        // symlink: el destino no puede resolverse fuera del contenedor
        if let resolved = try? URL(resolvingAliasFileAt: url).path, !resolved.hasPrefix(root) {
            throw PatchPackageError.unsafePath(relative)
        }
        return url
    }

    private func mutatePlist(_ url: URL, rule: PatchRule, log: (String) -> Void) throws {
        var dict = (NSDictionary(contentsOf: url) as? [String: Any]) ?? [:]
        guard let key = rule.key else { return }
        if rule.op == .plistRemove {
            dict.removeValue(forKey: key)
            log("plistRemove \(key)")
        } else {
            let value: Any
            switch rule.valueType ?? "string" {
            case "int":  value = Int(rule.value ?? "") ?? 0
            case "bool": value = (rule.value ?? "").lowercased() == "true"
            case "data": value = Data((rule.value ?? "").utf8)
            default:     value = rule.value ?? ""
            }
            dict[key] = value
            log("plistSet \(key) = \(value)")
        }
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
        try data.write(to: url, options: .atomic)
    }

    /// fileinfo es un CSV: nombre,hash,tamaño,…  Al reemplazar un bundle conviene quitar su
    /// línea para que el verificador del juego no la marque (y vuelva a pedirla del CDN).
    private func dropFromFileinfo(_ url: URL, bundleName: String, log: (String) -> Void) throws {
        guard !bundleName.isEmpty else { return }
        let text = try String(contentsOf: url, encoding: .isoLatin1)
        let kept = text.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.hasPrefix("\(bundleName),") }
        let out = kept.joined(separator: "\n")
        guard let bytes = out.data(using: .isoLatin1) else {
            throw PatchPackageError.badManifest("fileinfo no es texto Latin-1: \(url.lastPathComponent)")
        }
        try bytes.write(to: url, options: .atomic)
        log("fileinfoDrop \(bundleName)")
    }

    private func loadProjects() {
        guard let data = try? Data(contentsOf: projectsURL) else { return }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        projects = (try? dec.decode([AppliedProject].self, from: data)) ?? []
    }

    private func saveProjects() {
        let enc = JSONEncoder(); enc.outputStyle()
        enc.dateEncodingStrategy = .iso8601
        try? enc.encode(projects).write(to: projectsURL, options: .atomic)
    }
}

private extension JSONEncoder {
    func outputStyle() { outputFormatting = [.prettyPrinted, .sortedKeys] }
}
