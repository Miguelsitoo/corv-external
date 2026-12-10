//
//  ConfigView.swift — apartado 4: Config
//  Objetivo, rutas del contenedor, paquetes, Apply / Restore, Backup Center, ajustes y log.
//
import SwiftUI
import UniformTypeIdentifiers

struct ConfigView: View {
    @EnvironmentObject private var engine: AppEngine
    var body: some View { ConfigContent(engine: engine, cfg: engine.config) }
}

struct ConfigContent: View {
    @ObservedObject var engine: AppEngine
    @ObservedObject var cfg: ConfigStore
    @State private var showingImporter = false
    @State private var showingLog = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gutter) {
                    targetPicker
                    containerPaths
                    patchSection
                    backupCenter
                    preferences
                    logSection
                }
                .padding(Theme.gutter)
            }
            .background(Theme.surfaceAlt.ignoresSafeArea())
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Config").font(Theme.titleFont).foregroundStyle(Theme.ink)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { engine.refreshContainers() } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.data, .zip],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { urls.forEach { engine.importPatch(from: $0) } }
            }
            .sheet(isPresented: $showingLog) { LogSheet() .environmentObject(engine) }
        }
    }

    // MARK: Objetivo

    private var targetPicker: some View {
        CorvCard(title: "App objetivo", systemImage: "app.dashed") {
            if engine.containers.isEmpty {
                Text("No se ven contenedores. Instala esta app con acceso de fichero (TrollStore) para que el sistema deje leerlos.")
                    .font(Theme.bodyFont).foregroundStyle(Theme.accent)
            } else {
                Picker("App", selection: $engine.selectedBundleID) {
                    ForEach(engine.containers) { c in
                        Text("\(c.displayName)  ·  \(c.bundleID)").tag(c.bundleID)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.ink)
            }
        }
    }

    private var containerPaths: some View {
        CorvCard(title: "Rutas", systemImage: "folder") {
            VStack(alignment: .leading, spacing: 6) {
                if let t = engine.target {
                    pathLine("Documents", t.documentsURL.path)
                    pathLine("Library", t.libraryURL.path)
                    pathLine("Preferences", t.preferencesURL.path)
                    pathLine("Caches", t.cachesURL.path)
                } else {
                    Text("—").font(Theme.monoFont).foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }

    private func pathLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label).font(Theme.headFont).foregroundStyle(Theme.ink).frame(width: 86, alignment: .leading)
            Text(value).font(Theme.monoFont).foregroundStyle(Theme.inkSoft).textSelection(.enabled)
        }
    }

    // MARK: Paquetes + Apply/Restore

    private var patchSection: some View {
        CorvCard(title: "Parches", systemImage: "bandage") {
            VStack(alignment: .leading, spacing: 10) {
                if engine.packages.isEmpty {
                    Text("Sin paquetes. Importa un .corvpatch.").font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                } else {
                    ForEach(engine.packages) { pkg in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pkg.name).font(Theme.headFont).foregroundStyle(Theme.ink)
                                Text("\(pkg.rules.count) reglas · \(pkg.targetBundleID)")
                                    .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                            }
                            Spacer()
                            Button("Aplicar") { engine.apply(pkg) }
                                .buttonStyle(CorvButtonStyle(kind: .primary))
                        }
                        .padding(.vertical, 2)
                    }
                }
                HStack(spacing: 10) {
                    Button("Importar paquete…") { showingImporter = true }
                        .buttonStyle(CorvButtonStyle(kind: .secondary))
                    Button("Restore originals") { engine.restoreAll() }
                        .buttonStyle(CorvButtonStyle(kind: .danger))
                }
                if let busy = engine.busy {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.ink)
                        Text(busy).font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                    }
                }
            }
        }
    }

    // MARK: Backup Center

    private var backupCenter: some View {
        CorvCard(title: "Backup Center", systemImage: "clock.arrow.circlepath") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Instantáneas").font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Text("\(engine.snapshots.count) · \(bytes(engine.backups.storageUsage()))")
                        .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                }
                ForEach(engine.snapshots.prefix(6)) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.label).font(Theme.headFont).foregroundStyle(Theme.ink)
                            Text("\(s.bundleID) · \(s.entries.count) archivos · \(bytes(s.totalBytes))")
                                .font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer()
                        Button("Borrar") { engine.backups.delete(s); engine.snapshots = engine.backups.snapshots() }
                            .buttonStyle(CorvButtonStyle(kind: .secondary))
                    }
                    .padding(.vertical, 2)
                }
                if engine.snapshots.isEmpty {
                    Text("Aún no hay instantáneas: cada escritura crea una.").font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }

    // MARK: Preferencias

    private var preferences: some View {
        CorvCard(title: "Ajustes", systemImage: "switch.2") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Respaldo automático antes de escribir", isOn: $cfg.autoBackup).tint(Theme.ink)
                Toggle("Verificar SHA-256 de los archivos del paquete", isOn: $cfg.verifyHashes).tint(Theme.ink)
                Toggle("Quitar la entrada de fileinfo al reemplazar bundles", isOn: $cfg.dropFileinfo).tint(Theme.ink)
                Toggle("Avisar que hay que reiniciar el juego", isOn: $cfg.notifyRestart).tint(Theme.ink)
                Divider().overlay(Theme.hairline)
                HStack {
                    Text("Color secundario").font(Theme.bodyFont).foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Text(cfg.secondaryHex).font(Theme.monoFont).foregroundStyle(Theme.ink)
                    Circle().fill(Theme.ink).frame(width: 14, height: 14)
                }
                if let t = engine.target {
                    Button("Exportar config…") {
                        do { _ = try engine.config.exportConfig(of: t) { engine.note($0) } }
                        catch { engine.note("export falló: \(error.localizedDescription)") }
                    }
                    .buttonStyle(CorvButtonStyle(kind: .secondary))
                }
            }
        }
    }

    // MARK: Log

    private var logSection: some View {
        CorvCard(title: "Registro", systemImage: "text.alignleft") {
            VStack(alignment: .leading, spacing: 8) {
                Text(engine.log.first ?? "—")
                    .font(Theme.monoFont).foregroundStyle(Theme.inkSoft).lineLimit(3)
                Button("Ver todo") { showingLog = true }
                    .buttonStyle(CorvButtonStyle(kind: .secondary))
            }
        }
    }

    private func bytes(_ n: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file)
    }
}

struct LogSheet: View {
    @EnvironmentObject private var engine: AppEngine
    var body: some View {
        NavigationStack {
            List(engine.log, id: \.self) { line in
                Text(line).font(Theme.monoFont).foregroundStyle(Theme.ink)
            }
            .listStyle(.plain)
            .navigationTitle("Registro")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
    @Environment(\.dismiss) private var dismiss
}
