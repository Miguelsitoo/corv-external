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

// MARK: - Escáner

enum WardrobeScanner {

    /// Techo de nodos recorridos: el árbol de contentcache en un móvil real puede
    /// pasar de 200k entradas y se corta para no colgar el arranque.
    static let defaultMaxNodes = 260_000

    static func scan(containerRoot: URL, maxNodes: Int = defaultMaxNodes) -> [WardrobeItem] {
        let fm = FileManager.default
        let start = containerRoot.appendingPathComponent("Documents/contentcache", isDirectory: true)
        guard fm.fileExists(atPath: start.path) else { return [] }

        var merged: [String: (identity: String, gender: String, part: String,
                             category: WardrobeCategory, assets: [WardrobeAsset])] = [:]
        var nodes = 0

        guard let walker = fm.enumerator(at: start,
                                         includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                                         options: [.skipsHiddenFiles],
                                         errorHandler: nil) else { return [] }

        // Carpetas que llevan a avatarassets; el resto del árbol se poda.
        let pathKeep: Set<String> = ["contentcache", "documents", "compulsory", "temp",
                                     "ios", "multithread", "compulsoryres"]

        for case let url as URL in walker {
            nodes += 1
            if nodes > maxNodes { break }

            let lowerPath = url.path.lowercased()
            let inAvatar = lowerPath.contains("avatarassets")
            let name = url.lastPathComponent
            let lowerName = name.lowercased()

            if !inAvatar {
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                if isDir {
                    let keeps = pathKeep.contains(lowerName) || lowerName.hasPrefix("gameassetbundles")
                    if !keeps { walker.skipDescendants() }
                }
                continue
            }

            // el token obfuscado va después del primer punto: <asset>.<token>~3D
            let stem = name.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
                .first.map(String.init) ?? name
            guard let parsed = parse(stem: stem) else { continue }

            let variant = parsed.variant
            let path = relativePath(of: url, root: containerRoot)
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            let asset = WardrobeAsset(path: path, file: name, variant: variant, bytes: size)

            let slug = "\(parsed.gender)_\(parsed.part)_\(parsed.identity)"
            if var hit = merged[slug] {
                if !hit.assets.contains(where: { $0.path == asset.path }) { hit.assets.append(asset) }
                merged[slug] = hit
            } else {
                merged[slug] = (parsed.identity, parsed.gender, parsed.part, parsed.category, [asset])
            }
        }

        return merged.map { slug, v in
            WardrobeItem(id: slug,
                         identity: v.identity,
                         gender: v.gender,
                         part: v.part,
                         category: v.category,
                         assets: v.assets.sorted { $0.path < $1.path })
        }
        .sorted { ($0.category.rawValue, $0.title) < ($1.category.rawValue, $1.title) }
    }

    // MARK: Parseo del nombre

    static func parse(stem: String) -> (gender: String, part: String, identity: String,
                                        variant: String, category: WardrobeCategory)? {
        let tokens = stem.lowercased().split(separator: "_").map(String.init)
        guard tokens.count >= 3 else { return nil }

        let gender = tokens[0]
        guard ["male", "female", "unisex", "boy", "girl"].contains(gender) else { return nil }

        let part = tokens[1]
        guard let category = WardrobeCategory.forPart(part) else { return nil }

        var rest = Array(tokens.dropFirst(2))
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

        return (gender, part, rest.joined(separator: "_"), variant, category)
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
