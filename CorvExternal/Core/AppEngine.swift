//
//  AppEngine.swift — estado global de Corv External
//
import SwiftUI
import Combine

@MainActor
final class AppEngine: ObservableObject {

    // Catálogo de apps
    @Published var containers: [AppContainer] = []
    @Published var selectedBundleID: String = "com.dts.freefireth" {
        didSet {
            // cambiar de app objetivo vuelve a indexar su armario
            if oldValue != selectedBundleID { wardrobe.refresh(container: target) }
        }
    }

    // Paquetes y proyectos
    @Published var packages: [PatchPackage] = []
    @Published var projects: [AppliedProject] = []
    @Published var snapshots: [BackupSnapshot] = []

    // Skins
    @Published var skins: [Skin] = []

    // UI
    @Published var log: [String] = []
    @Published var busy: String? = nil
    @Published var lastError: String? = nil

    let locator = ContainerLocator()
    let backups = BackupStore()
    let engine = PatchEngine()
    let catalog = SkinCatalog()
    let config = ConfigStore()
    let wardrobe = WardrobeStore()

    init() {
        refreshContainers()
        refreshPackages()
        refreshSkins()
        projects = engine.projects
        snapshots = backups.snapshots()
        note("Corv External listo. Objetivo por defecto: \(selectedBundleID)")
        // Sin contenedor visible no hay nada que parchear: se intenta el bypass
        // de sandbox al arrancar, igual que hace la app de referencia.
        if target == nil { startKernelEscape() }
    }

    // MARK: Catálogos

    func refreshContainers() {
        do {
            containers = try locator.catalog(hint: kernelHint.isEmpty ? nil : kernelHint)
            note("contenedores detectados: \(containers.count)")
            if !containers.isEmpty, !containers.contains(where: { $0.bundleID == selectedBundleID }) {
                selectedBundleID = containers[0].bundleID
            }
        } catch {
            note("catálogo: \(error.localizedDescription)")
        }
        wardrobe.refresh(container: target)
    }

    func refreshPackages() {
        packages = catalog.installedPackages()
        note("paquetes disponibles: \(packages.count)")
    }

    func refreshSkins() {
        skins = catalog.installedSkins()
    }

    var target: AppContainer? { containers.first { $0.bundleID == selectedBundleID } }

    // MARK: Bypass de sandbox (kernel)

    @Published var kernelStatus: KernelStatus? = nil
    @Published var kernelDiagnostic: String = ""
    @Published var kernelBackend: String = "—"
    @Published var kernelBusy: Bool = false
    /// Ruta directa al contenedor del objetivo cuando el backend fue "lookup".
    @Published var kernelHint: String = ""

    var kernelSummary: String { KernelRunner.summary() }
    var kernelSupported: Bool { KernelRunner.supported() }
    var kernelAppGroup: String { KernelRunner.appGroup() }

    /// Ejecuta el intento de acceso (bad_query → worse_query → kernel) para poder
    /// leer contenedores ajenos. `force` reintenta aunque ya haya salido bien.
    func startKernelEscape(force: Bool = false) {
        guard !kernelBusy else { return }
        if kernelStatus?.isOK == true && !force { return }

        kernelBusy = true
        kernelDiagnostic = "ejecutando acceso…"
        note("acceso: \(KernelRunner.summary())")

        Task {
            let report = await KernelRunner.run()
            self.kernelBusy = false
            self.kernelStatus = report.status
            self.kernelDiagnostic = report.diagnostic
            self.kernelBackend = report.backend
            self.kernelHint = report.hintPath.hasPrefix("/") ? report.hintPath : ""

            if report.status.isOK {
                note("acceso: \(report.backend) OK · \(report.containers) contenedores visibles")
                self.refreshContainers()
                if self.target == nil {
                    note("acceso: funciona pero Free Fire no aparece; revisa que esté instalado")
                }
            } else {
                note("acceso: \(report.status.label) — \(report.diagnostic)")
            }
        }
    }

    // MARK: Apply / Restore (las dos funciones clave)

    func apply(_ pkg: PatchPackage) {
        busy = "Aplicando \(pkg.name)…"
        do {
            let project = try engine.apply(pkg, bundleID: selectedBundleID,
                                           hint: kernelHint.isEmpty ? nil : kernelHint) { [weak self] line in
                Task { @MainActor in self?.note(line) }
            }
            projects = engine.projects
            snapshots = backups.snapshots()
            note("APPLY OK · \(pkg.name)")
            if pkg.requiresRestart { note("cierra y abre el juego para ver el cambio") }
            _ = project
        } catch {
            lastError = error.localizedDescription
            note("APPLY ERROR · \(error.localizedDescription)")
        }
        busy = nil
    }

    func apply(skin: Skin) {
        do {
            let pkg = try catalog.package(for: skin, targetBundleID: selectedBundleID)
            apply(pkg)
        } catch {
            lastError = error.localizedDescription
            note("APPLY ERROR · \(error.localizedDescription)")
        }
    }

    func restore(project: AppliedProject) {
        busy = "Restaurando \(project.name)…"
        do {
            let n = try engine.restore(project: project,
                                       hint: kernelHint.isEmpty ? nil : kernelHint) { [weak self] line in
                Task { @MainActor in self?.note(line) }
            }
            projects = engine.projects
            snapshots = backups.snapshots()
            note("RESTORE OK · \(n) archivos originales")
        } catch {
            lastError = error.localizedDescription
            note("RESTORE ERROR · \(error.localizedDescription)")
        }
        busy = nil
    }

    func restoreAll() {
        for p in projects where p.active { restore(project: p) }
    }

    // MARK: Hint de contenedor (lookup)

    /// Ruta directa que devolvió el backend "lookup", o nil si el acceso fue por árbol.
    var containerHint: String? { kernelHint.isEmpty ? nil : kernelHint }

    // MARK: Importaciones (esquema corvexternal:// y Archivos)

    func handleIncoming(_ url: URL) {
        note("import: \(url.lastPathComponent)")
        if url.isFileURL {
            switch url.pathExtension.lowercased() {
            case "corvpatch": importPatch(from: url)
            case "corvcfg":
                do { let made = try config.importConfig(from: url) { [weak self] line in self?.note(line) }
                     importPatch(from: made) }
                catch { lastError = error.localizedDescription; note("config falló: \(error.localizedDescription)") }
            default:          importPatch(from: url)
            }
            return
        }
        // corvexternal://import?file=<ruta>
        if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let path = comps.queryItems?.first(where: { $0.name == "file" })?.value {
            importPatch(from: URL(fileURLWithPath: path))
        }
    }

    func importPatch(from url: URL) {
        do {
            let pkg = try PatchPackage.load(from: url)
            let dest = catalog.store(pkg: pkg, originalURL: url)
            note("paquete importado: \(pkg.name) (\(pkg.rules.count) reglas)")
            refreshPackages()
            _ = dest
        } catch {
            lastError = error.localizedDescription
            note("import falló: \(error.localizedDescription)")
        }
    }

    // MARK: Log

    func note(_ line: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        log.insert("[\(stamp)] \(line)", at: 0)
        if log.count > 400 { log.removeLast(log.count - 400) }
    }
}
