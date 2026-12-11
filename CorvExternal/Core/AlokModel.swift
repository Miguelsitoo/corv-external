//
//  AlokModel.swift — malla real de Alok (.corvmesh) y caché de texturas
//
//  alok.corvmesh lo genera _analysis/fbx2corv.py a partir de alok.fbx (FBX binario
//  7.4 del modelo DJ Alok que trae el ZIP). El formato es plano y sin matrices: cada
//  vértice ya viene en espacio de mundo, con los pies en y=0 y 1,80 unidades de alto,
//  así que SceneKit no tiene que recomponer ninguna jerarquía.
//
//  Disposición del binario (little endian):
//      u32 meshCount
//      por malla:
//          u16+utf8 name, material, model, texture
//          u32 vertexCount, u32 indexCount, f32 opacity
//          f32[3] posiciones · f32[3] normales · f32[2] uvs · u32 índices
//
//  Las texturas son las originales del modelo (kulit piel, rambut pelo, celana
//  pantalón, sepatu zapatos, kacamata gafas, baju chaqueta). La chaqueta no venía
//  como baju.png en el paquete: su atlas es el JPEG 20210528_115100.jpg, guardado
//  aquí como baju.jpg sin tocar un píxel.
//
import UIKit
import SceneKit

// MARK: - Malla

struct AlokMesh {
    let name: String
    let material: String
    let texture: String
    let opacity: CGFloat
    let positions: [SCNVector3]
    let normals: [SCNVector3]
    let uvs: [CGPoint]
    let indices: [UInt32]
    let boundsMin: SCNVector3
    let boundsMax: SCNVector3

    var triangles: Int { indices.count / 3 }
    var vertexCount: Int { positions.count }
}

enum AlokModelError: LocalizedError {
    case missingResource
    case truncated(String)
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .missingResource:  return "alok.corvmesh no está en el bundle"
        case .truncated(let s): return "malla truncada en \(s)"
        case .unreadable(let s): return "cabecera inválida en \(s)"
        }
    }
}

enum AlokModel {

    /// Se carga una sola vez por proceso: son 34.020 vértices.
    static let shared: Result<[AlokMesh], Error> = {
        do { return .success(try load()) }
        catch { return .failure(error) }
    }()

    static func load() throws -> [AlokMesh] {
        guard let url = locate() else {
            throw AlokModelError.missingResource
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return try parse(data)
    }

    /// El .corvmesh tiene que quedar SUELTO en la raíz del bundle. XcodeGen a
    /// veces lo deja dentro de una carpeta de grupo si el recurso se declara por
    /// directorio: aquí se prueban las rutas reales antes de rendirse, y si no
    /// aparece se busca una vez en todo el bundle (acotado).
    static func locate() -> URL? {
        let name = "alok"
        let ext = "corvmesh"
        if let url = Bundle.main.url(forResource: name, withExtension: ext) { return url }
        for dir in ["Resources/Alok", "Alok", "Resources", "Resources/Alok.corvmesh"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: dir) {
                return url
            }
        }
        let fm = FileManager.default
        guard let walker = fm.enumerator(at: Bundle.main.bundleURL,
                                         includingPropertiesForKeys: [.isRegularFileKey],
                                         options: [.skipsHiddenFiles]) else { return nil }
        var visited = 0
        for case let url as URL in walker {
            visited += 1
            if visited > 6_000 { break }
            if url.lastPathComponent == "\(name).\(ext)" { return url }
        }
        return nil
    }

    /// Resumen legible del estado de la malla (para el visor y el registro).
    static var describe: String {
        switch shared {
        case .success(let meshes):
            let verts = meshes.reduce(0) { $0 + $1.vertexCount }
            let tris = meshes.reduce(0) { $0 + $1.triangles }
            return "malla real · \(meshes.count) piezas · \(verts) vértices · \(tris) triángulos"
        case .failure(let error):
            return "malla no cargada: \(error.localizedDescription)"
        }
    }

    /// true sólo si la geometría está en memoria y es usable.
    static var isReady: Bool {
        if case .success = shared { return true }
        return false
    }

    static func parse(_ data: Data) throws -> [AlokMesh] {
        var meshes: [AlokMesh] = []
        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard raw.count > 8 else { throw AlokModelError.truncated("cabecera") }
            var offset = 0

            func u32() throws -> UInt32 {
                guard offset + 4 <= raw.count else { throw AlokModelError.truncated("u32@\(offset)") }
                let b0 = UInt32(raw[offset])
                let b1 = UInt32(raw[offset + 1])
                let b2 = UInt32(raw[offset + 2])
                let b3 = UInt32(raw[offset + 3])
                offset += 4
                return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
            }
            func f32() throws -> Float {
                Float(bitPattern: try u32())
            }
            /// El escritor guarda la longitud en **u16**, no en u32: leer 4 bytes aquí
            /// desplazaría el cursor 2 bytes por cadena y toda la malla saldría basura.
            func u16() throws -> UInt16 {
                guard offset + 2 <= raw.count else { throw AlokModelError.truncated("u16@\(offset)") }
                let b0 = UInt16(raw[offset])
                let b1 = UInt16(raw[offset + 1])
                offset += 2
                return b0 | (b1 << 8)
            }
            func text() throws -> String {
                let n = Int(try u16())
                guard n >= 0, offset + n <= raw.count else { throw AlokModelError.truncated("texto") }
                let slice = UnsafeRawBufferPointer(rebasing: raw[offset..<offset + n])
                offset += n
                return String(decoding: slice, as: UTF8.self)
            }

            let count = Int(try u32())
            guard count > 0, count < 512 else { throw AlokModelError.unreadable("meshCount=\(count)") }

            for _ in 0..<count {
                let name = try text()
                let material = try text()
                _ = try text()            // nombre del modelo original del FBX
                let texture = try text()

                let vertexCount = Int(try u32())
                let indexCount = Int(try u32())
                let opacity = CGFloat(try f32())
                guard vertexCount > 2, vertexCount < 4_000_000,
                      indexCount > 2, indexCount < 12_000_000 else {
                    throw AlokModelError.unreadable("\(name): \(vertexCount)v/\(indexCount)i")
                }

                var positions = [SCNVector3]()
                positions.reserveCapacity(vertexCount)
                var minB = SCNVector3(Float.greatestFiniteMagnitude,
                                      Float.greatestFiniteMagnitude,
                                      Float.greatestFiniteMagnitude)
                var maxB = SCNVector3(-Float.greatestFiniteMagnitude,
                                      -Float.greatestFiniteMagnitude,
                                      -Float.greatestFiniteMagnitude)
                for _ in 0..<vertexCount {
                    let x = try f32(), y = try f32(), z = try f32()
                    positions.append(SCNVector3(x, y, z))
                    minB = SCNVector3(Swift.min(minB.x, x), Swift.min(minB.y, y), Swift.min(minB.z, z))
                    maxB = SCNVector3(Swift.max(maxB.x, x), Swift.max(maxB.y, y), Swift.max(maxB.z, z))
                }

                var normals = [SCNVector3]()
                normals.reserveCapacity(vertexCount)
                for _ in 0..<vertexCount {
                    normals.append(SCNVector3(try f32(), try f32(), try f32()))
                }

                var uvs = [CGPoint]()
                uvs.reserveCapacity(vertexCount)
                for _ in 0..<vertexCount {
                    uvs.append(CGPoint(x: CGFloat(try f32()), y: CGFloat(try f32())))
                }

                var indices = [UInt32]()
                indices.reserveCapacity(indexCount)
                for _ in 0..<indexCount { indices.append(try u32()) }

                meshes.append(AlokMesh(name: name,
                                       material: material,
                                       texture: texture.lowercased(),
                                       opacity: opacity,
                                       positions: positions,
                                       normals: normals,
                                       uvs: uvs,
                                       indices: indices,
                                       boundsMin: minB,
                                       boundsMax: maxB))
            }
        }
        guard !meshes.isEmpty else { throw AlokModelError.unreadable("sin mallas") }
        return meshes
    }
}

// MARK: - Texturas

/// Carga las texturas del bundle y las recolorea cuando el operador elige una prenda.
///
/// El recoloreo no es un simple multiply: las texturas del modelo son casi negras y un
/// multiply las dejaría negras otra vez. Se usa la luminancia de la textura como
/// detalle y el color de la prenda como base, de modo que las arrugas, costuras y el
/// ribete dorado siguen leyéndose sobre el color elegido.
final class AlokTextureCache {

    static let shared = AlokTextureCache()

    private let lock = NSLock()
    private var originals: [String: UIImage] = [:]
    private var recolored: [String: UIImage] = [:]

    private init() {}

    func original(_ key: String) -> UIImage? {
        // Las claves de material pueden llevar sufijo propio ("kacamata.lens"):
        // el archivo real es el de la textura base.
        let lookup = key.split(separator: ".").first.map(String.init) ?? key
        lock.lock(); defer { lock.unlock() }
        if let hit = originals[lookup] { return hit }
        for ext in ["jpg", "png"] {
            if let url = Bundle.main.url(forResource: lookup, withExtension: ext),
               let img = UIImage(contentsOfFile: url.path) {
                originals[lookup] = img
                return img
            }
        }
        return nil
    }

    func image(_ key: String, tint: UIColor?) -> UIImage? {
        guard let base = original(key) else { return nil }
        guard let tint else { return base }
        let id = "\(key)#\(AlokTextureCache.hex(tint))"
        lock.lock()
        if let hit = recolored[id] { lock.unlock(); return hit }
        lock.unlock()

        guard let made = AlokTextureCache.colorize(base, tint: tint) else { return base }
        lock.lock(); recolored[id] = made; lock.unlock()
        return made
    }

    static func hex(_ color: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    /// Conserva el sombreado de la textura y le pone encima el tono de la prenda.
    static func colorize(_ image: UIImage, tint: UIColor) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0, w * h < 16_000_000 else { return nil }
        let bytesPerRow = w * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * h)
        let space = CGColorSpaceCreateDeviceRGB()

        var tr: CGFloat = 0, tg: CGFloat = 0, tb: CGFloat = 0, ta: CGFloat = 0
        tint.getRed(&tr, green: &tg, blue: &tb, alpha: &ta)

        let made: CGImage? = buffer.withUnsafeMutableBytes { raw -> CGImage? in
            guard let ctx = CGContext(data: raw.baseAddress,
                                      width: w, height: h,
                                      bitsPerComponent: 8,
                                      bytesPerRow: bytesPerRow,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                return nil
            }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

            let pixels = raw.bindMemory(to: UInt8.self)
            var i = 0
            while i + 3 < pixels.count {
                let alpha = Float(pixels[i + 3]) / 255.0
                if alpha > 0.004 {
                    // premultiplicado -> color real
                    let r = Float(pixels[i]) / 255.0 / alpha
                    let g = Float(pixels[i + 1]) / 255.0 / alpha
                    let b = Float(pixels[i + 2]) / 255.0 / alpha
                    let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    // 0.42 en las sombras, ~1.97 en las luces: el volumen del modelo sobrevive
                    let k = 0.42 + 1.55 * luma
                    let nr = min(1.0, Float(tr) * k)
                    let ng = min(1.0, Float(tg) * k)
                    let nb = min(1.0, Float(tb) * k)
                    pixels[i]     = UInt8(max(0, min(255, nr * alpha * 255)))
                    pixels[i + 1] = UInt8(max(0, min(255, ng * alpha * 255)))
                    pixels[i + 2] = UInt8(max(0, min(255, nb * alpha * 255)))
                }
                i += 4
            }
            return ctx.makeImage()
        }

        guard let out = made else { return nil }
        return UIImage(cgImage: out, scale: image.scale, orientation: image.imageOrientation)
    }
}
