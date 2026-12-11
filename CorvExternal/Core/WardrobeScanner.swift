//
//  WardrobeScanner.swift — catálogo real de ropa de Free Fire
//
//  No hay ninguna lista escrita a mano: se recorre el contenedor del juego y se
//  indexan los bundles que están en disco, con el nombre real de cada asset.
//
//  Estructura observada en el contenedor (dump verificado):
//      Documents/contentcache/Compulsory/ios/gameassetbundles/avatarassets/
//          newmale/<obXX>/wardrobe_<parte>/<slot|slot_n|overlay|overlay_n>/<asset>.<token>~3D
//      Documents/contentcache/Temp/ios/MultiThread/CompulsoryRes/gameassetbundles/avatarassets/…
//
//  Nombre de asset:   <gender>_<parte>_<identidad>[_<variante>][.<token>~3D]
//  ejemplos reales:   male_hair_cos_id_idol54_0_slot.rjhGR6~2F6OEoUxgtvnR1hlFYGc2I~3D
//                     male_bottom_cos_blackdress26_0_slot.1ioN1bE7eHr6dl~2By0Vdb3h~2FBLHM~3D
//                     female_shoe_cos_nb1re_ct_white_slot.HvOW9OZhN~2B8ygxvln6DJdAK962c~3D
//
//  De ahí salen los tres datos que pide el apartado:
//    · categoría  -> la carpeta wardrobe_<parte>
//    · ID         -> <identidad> (idol54, blackdress26, nb1re_ct_white …)
//    · archivo    -> la ruta concreta dentro del contenedor, que es la que se escribe
//
import Foundation

// MARK: - Categorías (las 7 del apartado)

enum WardrobeCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case outfits
    case head
    case masks
    case makeup
    case shirts
    case pants
    case shoes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .outfits: return "Trajes"
        case .head:    return "Cabeza"
        case .masks:   return "Máscaras"
        case .makeup:  return "Maquillajes"
        case .shirts:  return "Camisas"
        case .pants:   return "Pantalones"
        case .shoes:   return "Zapatos"
        }
    }

    /// Iconos SF Symbols presentes desde iOS 13/14 (no se usan símbolos de iOS 17).
    var icon: String {
        switch self {
        case .outfits: return "person.fill"
        case .head:    return "crown.fill"
        case .masks:   return "theatermasks.fill"
        case .makeup:  return "paintpalette.fill"
        case .shirts:  return "tshirt.fill"
        case .pants:   return "rectangle.portrait.fill"
        case .shoes:   return "figure.walk"
        }
    }

    /// Partes reales que caen en cada categoría (`wardrobe_<parte>` y `<gender>_<parte>_…`).
    var parts: [String] {
        switch self {
        case .outfits: return ["bundle", "bundles", "set", "sets", "suite", "outfit", "outfits", "tailor", "suit"]
        case .head:    return ["hair", "hat", "head", "helmet", "cap", "headwear"]
        case .masks:   return ["mask", "masks", "facemask"]
        case .makeup:  return ["face", "faces", "makeup", "make_up", "paint", "eyebrow"]
        case .shirts:  return ["shirt", "shirts", "top", "tshirt", "jacket", "coat", "vest"]
        case .pants:   return ["pants", "pant", "bottom", "bottoms", "shorts", "skirt"]
        case .shoes:   return ["shoe", "shoes", "boot", "boots", "sneaker", "sneakers", "footwear"]
        }
    }

    static func forPart(_ raw: String) -> WardrobeCategory? {
        var p = raw.lowercased()
        if p.hasPrefix("wardrobe_") { p = String(p.dropFirst("wardrobe_".count)) }
        for c in WardrobeCategory.allCases where c.parts.contains(p) { return c }
        return nil
    }
}

// MARK: - Modelos

struct WardrobeAsset: Identifiable, Hashable, Sendable {
    var id: String { path }
    let path: String        // relativa a la raíz del contenedor (empieza en Documents/…)
    let file: String        // nombre del archivo/bundle
    let variant: String     // slot | slot_n | overlay | overlay_n | bundle
    let bytes: Int
}

struct WardrobeItem: Identifiable, Hashable, Sendable {
    let id: String          // <gender>_<parte>_<identidad>  (clave única)
    let identity: String    // el ID real de la prenda: idol54, blackdress26, nb1re_ct_white…
    let gender: String      // male | female | unisex
    let part: String        // shirt, pants, shoe, hair, hat, mask, face, tailor…
    let category: WardrobeCategory
    let assets: [WardrobeAsset]

    var bytes: Int { assets.reduce(0) { $0 + $1.bytes } }
    var shortID: String { WardrobeItem.shortID(identity) }
    var title: String { WardrobeItem.pretty(identity) }
    var subtitle: String { "\(gender) · \(part) · \(assets.count) arch." }

    /// Quita los espacios de nombres que el juego antepone al id real.
    static func shortID(_ raw: String) -> String {
        var s = raw
        for p in ["cos_id_", "cos_", "nb1re_ct_", "nb1re_", "nb_", "id_"] where s.hasPrefix(p) {
            s.removeFirst(p.count)
            break
        }
        return s
    }

    static func pretty(_ raw: String) -> String {
        let base = shortID(raw).replacingOccurrences(of: "-", with: " ")
            .split(separator: "_").map { $0.capitalized }
        guard !base.isEmpty else { return raw }
        // "Idol 54" -> "Idol 54" (ya queda bien); "Blackdress 26" -> "Blackdress 26"
        return base.joined(separator: " ")
    }
}

// MARK: - Resultado del barrido

struct WardrobeScanResult: Sendable {
    let items: [WardrobeItem]
    let roots: Int
    let nodes: Int
    let unparsed: Int

    var summary: String {
        let assets = items.reduce(0) { $0 + $1.assets.count }
        return "\(items.count) prendas · \(assets) archivos · \(roots) raíces avatarassets · \(nodes) nodos"
            + (unparsed > 0 ? " · \(unparsed) nombres sin clasificar" : "")
    }
}

// MARK: - Escáner

enum WardrobeScanner {

    /// Techo de nodos recorridos: el árbol de contentcache en un móvil real puede
    /// pasar de 200k entradas y se corta para no colgar el arranque.
    static let defaultMaxNodes = 700_000

    /// Dos fases, porque una sola poda no sirve:
    ///
    ///  1. **Localizar** cada carpeta `avatarassets`. En el contenedor real hay 1.006
    ///     de ellas y casi todas cuelgan de un bundle con nombre ofuscado
    ///     (`ob55_12.a9QEwY4…~3D.assets/assets/arts/avatarassets`), así que una poda
    ///     por nombre de carpeta se comía justo las que importan y dejaba 0 prendas.
    ///  2. **Cosechar** cada una: se mira el nombre de cada hijo y, en cuanto un
    ///     nombre ya es una prenda (`male_hair_cos_id_idol54_0_slot.…`), se registra
    ///     y no se baja más: dentro del bundle no hay nada que indexar.
    static func scan(containerRoot: URL, maxNodes: Int = defaultMaxNodes) -> WardrobeScanResult {
        let fm = FileManager.default

        // Fase 1 — raíces
        var roots: [URL] = []
        var seenRoots = Set<String>()
        let seeds = [
            containerRoot.appendingPathComponent("Documents", isDirectory: true),
            containerRoot.appendingPathComponent("Library/Caches", isDirectory: true),
            containerRoot.appendingPathComponent("Library/Application Support", isDirectory: true),
            containerRoot.appendingPathComponent("Documents/contentcache/UGCCustom", isDirectory: true),
            containerRoot.appendingPathComponent("Documents/contentcache/Optional", isDirectory: true),
            containerRoot.appendingPathComponent("Documents/contentcache/Temp", isDirectory: true)
        ]
        for seed in seeds where fm.fileExists(atPath: seed.path) {
            for root in findAvatarRoots(in: seed, limit: 4096) where !seenRoots.contains(root.path) {
                seenRoots.insert(root.path)
                roots.append(root)
            }
        }
        guard !roots.isEmpty else {
            return WardrobeScanResult(items: [], roots: 0, nodes: 0, unparsed: 0)
        }

        // Fase 2 — cosecha
        var merged: [String: (identity: String, gender: String, part: String,
                             category: WardrobeCategory, assets: [WardrobeAsset])] = [:]
        var seenPaths = Set<String>()
        var nodes = 0
        var unparsed = 0

        for root in roots {
            var stack: [(URL, Int)] = [(root, 0)]
            while let (dir, depth) = stack.popLast() {
                guard depth < 16 else { continue }
                guard let entries = try? fm.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .fileSizeKey],
                    options: [.skipsHiddenFiles]) else { continue }

                let folderName = dir.lastPathComponent.lowercased()
                let folderPart = folderName.hasPrefix("wardrobe_")
                    ? String(folderName.dropFirst("wardrobe_".count))
                    : ""

                for url in entries {
                    nodes += 1
                    if nodes > maxNodes { break }

                    let name = url.lastPathComponent
                    // el token ofuscado va tras el primer punto: <asset>.<token>~3D
                    let stem = name.split(separator: ".", maxSplits: 1,
                                          omittingEmptySubsequences: false)
                        .first.map(String.init) ?? name

                    if let parsed = parse(stem: stem, folderPart: folderPart) {
                        let rel = relativePath(of: url, root: containerRoot)
                        guard !seenPaths.contains(rel) else { continue }
                        seenPaths.insert(rel)

                        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
                        let asset = WardrobeAsset(path: rel,
                                                  file: name,
                                                  variant: parsed.variant,
                                                  bytes: values?.fileSize ?? 0)
                        let slug = "\(parsed.gender)_\(parsed.part)_\(parsed.identity)"
                        if var hit = merged[slug] {
                            hit.assets.append(asset)
                            merged[slug] = hit
                        } else {
                            merged[slug] = (parsed.identity, parsed.gender, parsed.part,
                                            parsed.category, [asset])
                        }
                        continue   // dentro de una prenda no hay más prendas
                    }

                    let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                    if isDir {
                        stack.append((url, depth + 1))
                    } else if stem.contains("_cos_") || stem.contains("_nb") {
                        // Nombres con pinta de prenda que no encajan en ninguna de las
                        // 7 categorías: se cuentan para que el registro diga la verdad.
                        unparsed += 1
                    }
                }
                if nodes > maxNodes { break }
            }
            if nodes > maxNodes { break }
        }

        let items = merged.map { slug, v in
            WardrobeItem(id: slug,
                         identity: v.identity,
                         gender: v.gender,
                         part: v.part,
                         category: v.category,
                         assets: v.assets.sorted { $0.path < $1.path })
        }
        .sorted { ($0.category.rawValue, $0.title) < ($1.category.rawValue, $1.title) }

        return WardrobeScanResult(items: items, roots: roots.count,
                                  nodes: nodes, unparsed: unparsed)
    }

    /// Busca carpetas llamadas `avatarassets`. Sólo se baja por nombres que de verdad
    /// llevan a ellas; en cuanto se entra en un bundle (`*.assets`) se deja de podar,
    /// porque dentro la estructura es libre (`assets/arts/<pack>/avatarassets`).
    private static func findAvatarRoots(in seed: URL, limit: Int) -> [URL] {
        let fm = FileManager.default
        var found: [URL] = []
        var queue: [(URL, Int, Bool)] = [(seed, 0, false)]
        var visited = 0

        while let (dir, depth, deep) = queue.popLast() {
            guard depth < 14, visited < 400_000, found.count < limit else { break }
            guard let entries = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]) else { continue }

            for url in entries {
                visited += 1
                guard (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { continue }
                let name = url.lastPathComponent.lowercased()
                if name == "avatarassets" {
                    found.append(url)
                    if found.count >= limit { return found }
                    continue
                }
                let childDeep = deep
                    || name.hasSuffix(".assets")
                    || name.hasSuffix(".bundle")
                    || name == "arts"
                if childDeep || descends(name) {
                    queue.append((url, depth + 1, childDeep))
                }
            }
        }
        return found
    }

    /// Nombres de carpeta que pueden llevar a un `avatarassets` en cualquier versión
    /// del juego: carpetas fijas + cualquier bundle Unity (`*.assets`).
    private static func descends(_ name: String) -> Bool {
        if name.hasSuffix(".assets") || name.hasSuffix(".bundle") { return true }
        if name.hasPrefix("ob") && name.count <= 8 { return true }
        let keep: Set<String> = [
            "documents", "library", "caches", "cache", "application support",
            "contentcache", "compulsory", "optional", "temp", "ios", "android",
            "multithread", "compulsoryres", "optionalavatarres", "gameassetbundles",
            "assets", "arts", "ipcooperation", "wb", "__aboptional", "bundles",
            "resource", "resources", "res", "download", "downloads", "assetbundles",
            "avatar", "characters", "wardrobe"
        ]
        return keep.contains(name)
    }

    // MARK: Parseo del nombre

    static func parse(stem: String, folderPart: String = "")
        -> (gender: String, part: String, identity: String,
            variant: String, category: WardrobeCategory)? {

        let tokens = stem.lowercased().split(separator: "_").map(String.init)
        guard tokens.count >= 2 else { return nil }

        var gender = "unisex"
        var part: String
        var rest: [String]

        let genders: Set<String> = ["male", "female", "unisex", "boy", "girl"]

        if genders.contains(tokens[0]), tokens.count >= 3 {
            // male_hair_cos_id_idol54_0_slot
            gender = tokens[0]
            part = tokens[1]
            rest = Array(tokens.dropFirst(2))
        } else if WardrobeCategory.forPart(tokens[0]) != nil {
            // shirt_idol54_0_slot (sin género en el nombre)
            part = tokens[0]
            rest = Array(tokens.dropFirst(1))
        } else if !folderPart.isEmpty, WardrobeCategory.forPart(folderPart) != nil {
            // el nombre no repite la parte porque la dice la carpeta wardrobe_<parte>
            part = folderPart
            if genders.contains(tokens[0]) {
                gender = tokens[0]
                rest = Array(tokens.dropFirst(1))
            } else {
                rest = tokens
            }
        } else {
            return nil
        }

        guard let category = WardrobeCategory.forPart(part) else { return nil }

        // variantes que el juego cuelga del final del nombre
        let variantTokens: Set<String> = ["slot", "overlay", "bundle", "def", "default"]
        let noise: Set<String> = ["n", "0", "1", "2", "3", "l", "h"]
        var variant = "slot"
        var gotVariant = false
        var trimming = true
        while trimming, !rest.isEmpty {
            let last = rest[rest.count - 1]
            if variantTokens.contains(last) {
                if !gotVariant { variant = last; gotVariant = true }
                rest.removeLast()
            } else if noise.contains(last) {
                rest.removeLast()
            } else {
                trimming = false
            }
        }
        guard !rest.isEmpty else { return nil }

        let identity = rest.joined(separator: "_")
        // "slot", "overlay", números sueltos… no son prendas aunque la carpeta
        // diga wardrobe_shirt: sin este filtro el catálogo se llenaba de basura.
        let junk: Set<String> = ["slot", "overlay", "bundle", "def", "default", "n", "l", "h"]
        guard identity.count >= 2, identity.count <= 120,
              !junk.contains(identity),
              Int(identity) == nil else { return nil }

        return (gender, part, identity, variant, category)
    }

    /// Ruta relativa a la raíz del contenedor (con separador "/").
    private static func relativePath(of url: URL, root: URL) -> String {
        let full = url.standardizedFileURL.path
        let base = root.standardizedFileURL.path
        guard full.hasPrefix(base) else { return url.lastPathComponent }
        var rel = String(full.dropFirst(base.count))
        while rel.hasPrefix("/") { rel.removeFirst() }
        return rel
    }
}
