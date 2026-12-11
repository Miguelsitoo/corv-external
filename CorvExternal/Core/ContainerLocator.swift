//
//  ContainerLocator.swift — catálogo de apps y acceso a sus contenedores
//
//  MÉTODO (idéntico al de la app de referencia 3106):
//   1. Data containers:  /private/var/mobile/Containers/Data/Application/<UUID>/
//      El bundle id se obtiene leyendo
//      <UUID>/.com.apple.mobile_container_manager.metadata.plist -> MCMMetadataIdentifier
//   2. Bundle containers: /private/var/containers/Bundle/Application/<UUID>/<App>.app
//      (mismo metadata plist, campo MCMMetadataIdentifier)
//   3. Grupos compartidos:
//      FileManager.containerURL(forSecurityApplicationGroupIdentifier:)  (+ barrido de
//      /private/var/mobile/Containers/Shared/AppGroup/* con el mismo metadata plist)
//
//  Esto sólo devuelve datos si el proceso tiene acceso de fichero fuera de su
//  sandbox. Hay dos caminos, y la app intenta el primero sola:
//   1. Cadena de kernel (Kernel/CorvKernel.m): kexploit + sandbox_escape sobre el
//      propio proceso. Funciona en un iPhone sin jailbreak dentro de la tabla de
//      offsets (iOS 17.0 – 26.0.x).
//   2. Instalación tipo TrollStore (platform-application / no-sandbox).
//  Sin ninguno de los dos el sistema devuelve vacío o permiso denegado: no es un
//  fallo de este código.
//
import Foundation

struct AppContainer: Identifiable, Hashable {
    let id: String              // UUID del contenedor de datos
    let bundleID: String
    let dataURL: URL            // …/Data/Application/<UUID>
    let bundleURL: URL?         // …/Bundle/Application/<UUID>/X.app
    let groupURLs: [URL]

    var documentsURL: URL { dataURL.appendingPathComponent("Documents", isDirectory: true) }
    var libraryURL: URL { dataURL.appendingPathComponent("Library", isDirectory: true) }
    var preferencesURL: URL { libraryURL.appendingPathComponent("Preferences", isDirectory: true) }
    var cachesURL: URL { libraryURL.appendingPathComponent("Caches", isDirectory: true) }
    var temporaryURL: URL { dataURL.appendingPathComponent("tmp", isDirectory: true) }

    var displayName: String {
        if let bundleURL,
           let dict = NSDictionary(contentsOf: bundleURL.appendingPathComponent("Info.plist")),
           let name = (dict["CFBundleDisplayName"] as? String) ?? (dict["CFBundleName"] as? String) {
            return name
        }
        return bundleID
    }
}

enum ContainerError: LocalizedError {
    case noPermission(String)
    case notFound(String)

    var errorDescription: String? {
        switch self {
        case .noPermission(let p): return "Sin permiso para leer \(p). Ejecuta la cadena de acceso en Settings (o instala con TrollStore)."
        case .notFound(let id):    return "No existe el contenedor de \(id)."
        }
    }
}

struct ContainerLocator {

    private static let dataRoots = [
        "/private/var/mobile/Containers/Data/Application",
        "/var/mobile/Containers/Data/Application"
    ]
    private static let bundleRoots = [
        "/private/var/containers/Bundle/Application",
        "/var/containers/Bundle/Application"
    ]
    private static let groupRoots = [
        "/private/var/mobile/Containers/Shared/AppGroup",
        "/var/mobile/Containers/Shared/AppGroup"
    ]
    private static let metadataName = ".com.apple.mobile_container_manager.metadata.plist"

    // MARK: Catálogo

    /// Todas las apps con contenedor de datos visible (ordenadas por nombre visible).
    /// `hint` es la ruta directa que devuelve el backend "lookup": se añade aunque
    /// el árbol .../Data/Application no se pueda listar.
    func catalog(hint: String? = nil) throws -> [AppContainer] {
        var byBundle: [String: AppContainer] = [:]
        let bundles = bundleIndex()

        for root in Self.dataRoots {
            guard let uuids = try? FileManager.default.contentsOfDirectory(atPath: root) else { continue }
            for uuid in uuids {
                let dataURL = URL(fileURLWithPath: root).appendingPathComponent(uuid, isDirectory: true)
                guard let bundleID = bundleID(ofContainer: dataURL) else { continue }
                let bundleURL = bundles[bundleID]
                byBundle[bundleID] = AppContainer(
                    id: uuid,
                    bundleID: bundleID,
                    dataURL: dataURL,
                    bundleURL: bundleURL,
                    groupURLs: groupURLs(for: bundleID)
                )
            }
        }

        if let hint, hint.hasPrefix("/") {
            let dataURL = URL(fileURLWithPath: hint, isDirectory: true)
            if let bundleID = bundleID(ofContainer: dataURL) {
                byBundle[bundleID] = AppContainer(
                    id: dataURL.lastPathComponent,
                    bundleID: bundleID,
                    dataURL: dataURL,
                    bundleURL: bundles[bundleID],
                    groupURLs: groupURLs(for: bundleID)
                )
            }
        }

        return byBundle.values.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    func container(for bundleID: String, hint: String? = nil) throws -> AppContainer {
        if let hit = try catalog(hint: hint).first(where: { $0.bundleID == bundleID }) { return hit }
        throw ContainerError.notFound(bundleID)
    }

    /// Las apps instaladas cuyos *datos* no son visibles también aparecen aquí (bundle
    /// container), útil para elegir objetivo aunque el data container esté oculto.
    func installedBundleIDs() -> [String] { Array(bundleIndex().keys).sorted() }

    // MARK: Piezas

    private func bundleIndex() -> [String: URL] {
        var out: [String: URL] = [:]
        let fm = FileManager.default
        for root in Self.bundleRoots {
            guard let uuids = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for uuid in uuids {
                let appRoot = URL(fileURLWithPath: root).appendingPathComponent(uuid, isDirectory: true)
                guard let entries = try? fm.contentsOfDirectory(at: appRoot, includingPropertiesForKeys: nil) else { continue }
                for app in entries where app.pathExtension == "app" {
                    if let id = bundleID(ofContainer: appRoot.appendingPathComponent(app.lastPathComponent, isDirectory: true))
                        ?? bundleIdentifier(fromInfoPlist: app) {
                        out[id] = app
                    }
                }
            }
        }
        return out
    }

    private func bundleID(ofContainer url: URL) -> String? {
        let meta = url.appendingPathComponent(Self.metadataName)
        guard let dict = NSDictionary(contentsOf: meta) else { return nil }
        return dict["MCMMetadataIdentifier"] as? String
    }

    private func bundleIdentifier(fromInfoPlist app: URL) -> String? {
        let dict = NSDictionary(contentsOf: app.appendingPathComponent("Info.plist"))
        return dict?["CFBundleIdentifier"] as? String
    }

    private func groupURLs(for bundleID: String) -> [URL] {
        var urls: [URL] = []
        let fm = FileManager.default
        for root in Self.groupRoots {
            guard let entries = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for name in entries {
                let url = URL(fileURLWithPath: root).appendingPathComponent(name, isDirectory: true)
                // `self.` obligatorio: el parámetro `bundleID` oculta el método homónimo.
                if let id = self.bundleID(ofContainer: url), id.hasSuffix(bundleID) {
                    urls.append(url)
                }
            }
        }
        // grupo propio del bundle id (sólo funciona si está en el entitlements de Corv)
        if let own = fm.containerURL(forSecurityApplicationGroupIdentifier: "group.\(bundleID)") {
            urls.append(own)
        }
        return urls
    }
}
