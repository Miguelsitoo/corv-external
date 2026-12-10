//
//  ConfigStore.swift — ajustes de la app y paquetes de configuración (.corvcfg)
//
//  Los ajustes se guardan en UserDefaults con @Published (para que la UI reaccione).
//  El paquete .corvcfg es un ZIP «stored» con los plists de Library/Preferences del app
//  objetivo; al importarlo se convierte en reglas `replace` y se aplica con el mismo motor
//  (Apply / Restore originals).
//
import SwiftUI
import Combine

final class ConfigStore: ObservableObject {

    private let fm = FileManager.default
    private let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

    @Published var autoBackup: Bool     { didSet { put("corv.autoBackup", autoBackup) } }
    @Published var verifyHashes: Bool   { didSet { put("corv.verifyHashes", verifyHashes) } }
    @Published var dropFileinfo: Bool   { didSet { put("corv.dropFileinfo", dropFileinfo) } }
    @Published var notifyRestart: Bool  { didSet { put("corv.notifyRestart", notifyRestart) } }
    @Published var targetBundle: String { didSet { put("corv.targetBundle", targetBundle) } }
    @Published var secondaryHex: String { didSet { put("corv.secondaryHex", secondaryHex) } }

    init() {
        autoBackup    = Self.get("corv.autoBackup", true)
        verifyHashes  = Self.get("corv.verifyHashes", true)
        dropFileinfo  = Self.get("corv.dropFileinfo", true)
        notifyRestart = Self.get("corv.notifyRestart", true)
        targetBundle  = Self.get("corv.targetBundle", "com.dts.freefireth")
        secondaryHex  = Self.get("corv.secondaryHex", "#0B0B0D")
    }

    private func put(_ key: String, _ value: Any) { UserDefaults.standard.set(value, forKey: key) }
    private static func get(_ key: String, _ def: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? def
    }
    private static func get(_ key: String, _ def: String) -> String {
        UserDefaults.standard.string(forKey: key) ?? def
    }

    private var cfgRoot: URL {
        let u = docs.appendingPathComponent("CorvExternal/ConfigPackages", isDirectory: true)
        try? fm.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    // MARK: Export — Preferences del app objetivo -> .corvcfg

    @discardableResult
    func exportConfig(of container: AppContainer, log: (String) -> Void) throws -> URL {
        let files = ((try? fm.contentsOfDirectory(at: container.preferencesURL,
                                                  includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "plist" }
        guard !files.isEmpty else { throw PatchPackageError.badManifest("no hay Preferences que exportar") }

        let out = cfgRoot.appendingPathComponent("\(container.bundleID).corvcfg")
        try? fm.removeItem(at: out)

        var entries: [(name: String, data: Data)] = []
        for f in files { entries.append(("Preferences/\(f.lastPathComponent)", try Data(contentsOf: f))) }
        try ZipWriter.write(entries: entries, to: out)
        log("exportado \(out.lastPathComponent) con \(entries.count) plists")
        return out
    }

    // MARK: Import — .corvcfg -> paquete listo para aplicar

    @discardableResult
    func importConfig(from url: URL, log: (String) -> Void) throws -> URL {
        let zip = try ZipReader(url: url)
        var entries: [(name: String, data: Data)] = []
        for e in zip.entries where !e.isDirectory && e.name.hasPrefix("Preferences/") {
            entries.append((e.name, try zip.read(e)))
        }
        guard !entries.isEmpty else { throw PatchPackageError.badManifest("el .corvcfg no trae plists") }

        var rules: [[String: Any]] = []
        for e in entries {
            rules.append(["op": "replace",
                          "dest": "Library/\(e.name)",
                          "source": e.name,
                          "sha256": e.data.sha256Hex,
                          "optional": true])
        }
        let manifest: [String: Any] = [
            "schema": 1,
            "id": "config-\(UUID().uuidString.prefix(6))",
            "name": url.deletingPathExtension().lastPathComponent,
            "author": "Corv External",
            "targetBundleID": targetBundle,
            "category": "config",
            "requiresRestart": true,
            "rules": rules
        ]
        let out = cfgRoot.appendingPathComponent("\(url.deletingPathExtension().lastPathComponent).corvpatch")
        try ZipWriter.write(manifest: manifest, entries: entries, to: out)
        log("config importado: \(entries.count) plists → \(out.lastPathComponent)")
        return out
    }
}

/// Escritor ZIP mínimo (entradas «stored», CRC correcto). Sirve para .corvcfg y para
/// materializar paquetes que se arman dentro de la app (skins, configs).
enum ZipWriter {

    static func write(manifest: [String: Any]? = nil,
                      entries: [(name: String, data: Data)],
                      to url: URL) throws {
        var body = Data()
        var central = Data()
        var count = 0

        func add(_ name: String, _ data: Data) {
            let offset = body.count
            let crc = CRC32.compute(data)
            body.append(localHeader(name: name, crc: crc, size: data.count))
            body.append(data)
            central.append(centralHeader(name: name, crc: crc, size: data.count, offset: offset))
            count += 1
        }

        if let manifest {
            let mdata = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
            add("manifest.json", mdata)
        }
        for e in entries { add(e.name, e.data) }

        var archive = body
        let centralOffset = archive.count
        archive.append(central)
        archive.append(endOfCentral(count: count, centralSize: central.count, centralOffset: centralOffset))
        try archive.write(to: url, options: .atomic)
    }

    // MARK: Piezas

    private static func localHeader(name: String, crc: UInt32, size: Int) -> Data {
        var d = Data([0x50, 0x4b, 0x03, 0x04])
        d.append(u16(20)); d.append(u16(0))          // versión, flags
        d.append(u16(0))                             // método: 0 = stored
        d.append(u16(0)); d.append(u16(0))           // hora, fecha
        d.append(u32(crc)); d.append(u32(UInt32(size))); d.append(u32(UInt32(size)))
        d.append(u16(UInt16(name.utf8.count))); d.append(u16(0))
        d.append(Data(name.utf8))
        return d
    }

    private static func centralHeader(name: String, crc: UInt32, size: Int, offset: Int) -> Data {
        var d = Data([0x50, 0x4b, 0x01, 0x02])
        d.append(u16(20)); d.append(u16(20)); d.append(u16(0)); d.append(u16(0))
        d.append(u16(0)); d.append(u16(0))           // hora, fecha
        d.append(u32(crc)); d.append(u32(UInt32(size))); d.append(u32(UInt32(size)))
        d.append(u16(UInt16(name.utf8.count)))
        d.append(u16(0)); d.append(u16(0)); d.append(u16(0)); d.append(u16(0))
        d.append(u32(0)); d.append(u32(UInt32(offset)))
        d.append(Data(name.utf8))
        return d
    }

    private static func endOfCentral(count: Int, centralSize: Int, centralOffset: Int) -> Data {
        var d = Data([0x50, 0x4b, 0x05, 0x06])
        d.append(u16(0)); d.append(u16(0))
        d.append(u16(UInt16(count))); d.append(u16(UInt16(count)))
        d.append(u32(UInt32(centralSize))); d.append(u32(UInt32(centralOffset)))
        d.append(u16(0))
        return d
    }

    private static func u16(_ v: UInt16) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
    private static func u32(_ v: UInt32) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
}

enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { i -> UInt32 in
        var c = UInt32(i)
        for _ in 0..<8 { c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB8_8320 : c >> 1 }
        return c
    }
    static func compute(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffff_ffff
        for b in data { crc = (crc >> 8) ^ table[Int((crc ^ UInt32(b)) & 0xff)] }
        return ~crc
    }
}
