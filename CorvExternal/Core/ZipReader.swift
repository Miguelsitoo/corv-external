//
//  ZipReader.swift — lector ZIP mínimo (stored + deflate) sin dependencias
//
//  Los paquetes de Corv (.corvpatch / .corvcfg) son ZIP con manifest.json dentro, igual que
//  en la app de referencia. Se lee el directorio central y se descomprime con zlib a través
//  de `Compression` (deflate en crudo: se antepone la cabecera zlib 0x78 0x01 y el adler32).
//
import Foundation
import Compression

struct ZipEntry {
    let name: String
    let isDirectory: Bool
    let uncompressedSize: Int
    let compressedSize: Int
    let compressionMethod: UInt16
    let localHeaderOffset: Int
}

enum ZipError: LocalizedError {
    case badArchive, unsupported(String), inflateFailed(String)
    var errorDescription: String? {
        switch self {
        case .badArchive:                 return "Archivo ZIP inválido o truncado."
        case .unsupported(let m):         return "Método de compresión no soportado: \(m)"
        case .inflateFailed(let name):    return "No se pudo descomprimir \(name)"
        }
    }
}

final class ZipReader {
    private let data: Data

    init(url: URL) throws { self.data = try Data(contentsOf: url) }

    // MARK: Directorio central

    lazy var entries: [ZipEntry] = (try? readCentralDirectory()) ?? []

    func entry(named name: String) -> ZipEntry? {
        entries.first { $0.name == name || $0.name == "/" + name }
    }

    func read(_ entry: ZipEntry) throws -> Data {
        let lho = entry.localHeaderOffset
        guard lho + 30 <= data.count else { throw ZipError.badArchive }
        // Local file header: firma(4) vers(2) flags(2) método(2) hora(2) fecha(2) crc(4)
        //                    comp(4) uncomp(4) nombreLen(2) extraLen(2) nombre extra datos
        let nameLen = Int(u16(lho + 26))
        let extraLen = Int(u16(lho + 28))
        let start = lho + 30 + nameLen + extraLen
        guard start + entry.compressedSize <= data.count else { throw ZipError.badArchive }
        let raw = data.subdata(in: start..<(start + entry.compressedSize))
        switch entry.compressionMethod {
        case 0: return raw
        case 8: return try Self.inflateRaw(raw, expected: entry.uncompressedSize, name: entry.name)
        default: throw ZipError.unsupported("método \(entry.compressionMethod)")
        }
    }

    func json(named name: String) throws -> [String: Any] {
        guard let e = entry(named: name) else { throw ZipError.badArchive }
        let d = try read(e)
        guard let obj = try JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw ZipError.badArchive }
        return obj
    }

    // MARK: Internos

    private func readCentralDirectory() throws -> [ZipEntry] {
        let n = data.count
        guard n > 22 else { throw ZipError.badArchive }
        // End of central directory (firma 0x06054b50), buscando hacia atrás en 64 KB
        let searchStart = max(0, n - 66_000)
        var eocd = -1
        var i = n - 22
        while i >= searchStart {
            if u32(i) == 0x0605_4b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw ZipError.badArchive }
        let count = Int(u16(eocd + 10))
        var p = Int(u32(eocd + 16))
        var out: [ZipEntry] = []
        for _ in 0..<count {
            guard u32(p) == 0x0201_4b50 else { break }
            let method = u16(p + 10)
            let compSize = Int(u32(p + 20))
            let uncompSize = Int(u32(p + 24))
            let nameLen = Int(u16(p + 28))
            let extraLen = Int(u16(p + 30))
            let commentLen = Int(u16(p + 32))
            let lho = Int(u32(p + 42))
            let name = String(decoding: data.subdata(in: (p + 46)..<(p + 46 + nameLen)), as: UTF8.self)
            out.append(ZipEntry(name: name,
                                isDirectory: name.hasSuffix("/"),
                                uncompressedSize: uncompSize,
                                compressedSize: compSize,
                                compressionMethod: method,
                                localHeaderOffset: lho))
            p += 46 + nameLen + extraLen + commentLen
        }
        return out
    }

    private func u16(_ off: Int) -> UInt16 {
        guard off + 2 <= data.count else { return 0 }
        return data.subdata(in: off..<(off + 2)).withUnsafeBytes { $0.loadUnaligned(as: UInt16.self) }.littleEndian
    }
    private func u32(_ off: Int) -> UInt32 {
        guard off + 4 <= data.count else { return 0 }
        return data.subdata(in: off..<(off + 4)).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }.littleEndian
    }

    /// deflate en crudo -> se envuelve como zlib (0x78 0x01 + datos + adler32) y se infla.
    static func inflateRaw(_ raw: Data, expected: Int, name: String) throws -> Data {
        var wrapped = Data([0x78, 0x01])
        wrapped.append(raw)
        var adler = Adler32()
        adler.update(raw)
        var be = adler.value.bigEndian
        withUnsafeBytes(of: &be) { wrapped.append(contentsOf: $0) }

        let capacity = max(expected, 64 * 1024)
        var out = Data(count: capacity)
        let written: Int = out.withUnsafeMutableBytes { dst in
            wrapped.withUnsafeBytes { src in
                compression_decode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, capacity,
                                          src.bindMemory(to: UInt8.self).baseAddress!, wrapped.count,
                                          nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { throw ZipError.inflateFailed(name) }
        out.removeSubrange(written..<out.count)
        return out
    }
}

struct Adler32 {
    private(set) var value: UInt32 = 1
    mutating func update(_ data: Data) {
        let mod: UInt32 = 65521
        var a = value & 0xffff, b = (value >> 16) & 0xffff
        for byte in data {
            a = (a + UInt32(byte)) % mod
            b = (b + a) % mod
        }
        value = (b << 16) | a
    }
}
