//
//  ConfigView.swift — apartado 4: Settings
//
//  Objetivo, rutas del contenedor, paquetes, respaldos, preferencias y registro.
//  Las acciones son las mismas de siempre (aplicar, restaurar, exportar); lo que
//  cambia es la organización: bloques con rótulo, filas uniformes y nada de botones
//  sueltos sin jerarquía.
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
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    CorvScreenHeader(overline: "Corv External", title: "Settings",
                                     subtitle: "Objetivo, archivos y preferencias") {
                        Button { engine.refreshContainers() } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(Theme.surface))
                                .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    CorvSectionHeader(text: "Acceso")
                    kernelCard

                    CorvSectionHeader(text: "Objetivo")
                    targetPicker

                    CorvSectionHeader(text: "Contenedor")
                    containerPaths

                    CorvSectionHeader(text: "Parches", trailing: "\(engine.packages.count)")
                    patchSection

                    CorvSectionHeader(text: "Respaldos", trailing: "\(engine.snapshots.count)")
                    backupCenter

                    CorvSectionHeader(text: "Preferencias")
                    preferences

                    CorvSectionHeader(text: "Registro")
                    logSection
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(CorvScreenBackground())
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.data, .zip],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { urls.forEach { engine.importPatch(from: $0) } }
            }
            .sheet(isPresented: $showingLog) { LogSheet().environmentObject(engine) }
        }
    }

    // MARK: Acceso (bypass de sandbox)

    private var kernelCard: some View {
        CorvCard(title: "Acceso al sistema", systemImage: "cpu") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(kernelColor)
                        .frame(width: 7, height: 7)
                    Text(kernelTitle)
                        .font(Theme.headFont)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    if engine.kernelBusy {
                        ProgressView().tint(Theme.ink).scaleEffect(0.8)
                    } else {
                        CorvBadge(text: engine.kernelStatus?.label ?? "sin ejecutar",
                                  filled: engine.kernelStatus?.isOK == true)
                    }
                }

                Text(engine.kernelSummary)
                    .font(Theme.monoFont)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .truncationMode(.middle)

                Text(kernelMessage)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Text("BACKEND")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(Theme.inkFaint)
                    Spacer()
                    Text(engine.kernelBackend)
                        .font(Theme.monoFont)
                        .foregroundStyle(engine.kernelStatus?.isOK == true ? Theme.ink : Theme.inkSoft)
                }
                .padding(.vertical, 2)

                HStack {
                    Text("APP GROUP")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(Theme.inkFaint)
                    Spacer()
                    Text(engine.kernelAppGroup)
                        .font(Theme.monoFont)
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.vertical, 2)

                HStack(spacing: 8) {
                    Button(engine.kernelStatus?.isOK == true ? "Reejecutar" : "Ejecutar acceso") {
                        engine.startKernelEscape(force: true)
                    }
                    .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
                    .disabled(engine.kernelBusy || !engine.kernelSupported || engine.kernelStatus == .retryNeeded)

                    CorvBadge(text: engine.kernelSupported ? "compatible" : "no disponible")
                }
            }
        }
    }

    private var kernelColor: Color {
        if engine.kernelBusy { return Theme.ink }
        if engine.kernelStatus?.isOK == true { return Color(red: 0.20, green: 0.70, blue: 0.40) }
        return engine.kernelStatus == nil ? Theme.inkFaint : Theme.accent
    }

    private var kernelTitle: String {
        if engine.kernelBusy { return "Ejecutando…" }
        guard let status = engine.kernelStatus else { return "Sin ejecutar" }
        return status.isOK ? "Acceso activo" : "Sin acceso"
    }

    private var kernelMessage: String {
        if engine.kernelBusy {
            return "El acceso corre en segundo plano; la app sigue respondiendo."
        }
        guard let status = engine.kernelStatus else {
            return "bad_query (iOS 26.0 – 26.6.1) · worse_query (26.7+ con App Group) · kernel (17.0 – 26.0.x). Sin jailbreak."
        }
        guard !engine.kernelDiagnostic.isEmpty else { return status.detail }
        return "\(status.detail) · \(engine.kernelDiagnostic)"
    }

    // MARK: Objetivo

    private var targetPicker: some View {
        CorvCard(title: "App objetivo", systemImage: "app.dashed") {
            if engine.containers.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text("No se ven contenedores. Ejecuta la cadena de acceso o instala la app con acceso de fichero (TrollStore).")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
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

    // MARK: Rutas

    private var containerPaths: some View {
        CorvCard(title: "Rutas", systemImage: "folder") {
            VStack(alignment: .leading, spacing: 9) {
                if let t = engine.target {
                    pathLine("Documents", t.documentsURL.path)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    pathLine("Library", t.libraryURL.path)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    pathLine("Preferences", t.preferencesURL.path)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    pathLine("Caches", t.cachesURL.path)
                } else {
                    Text("Sin contenedor seleccionado")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkFaint)
                }
            }
        }
    }

    private func pathLine(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Theme.inkFaint)
            Text(value)
                .font(Theme.monoFont)
                .foregroundStyle(Theme.inkSoft)
                .textSelection(.enabled)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Paquetes + Aplicar/Restaurar

    private var patchSection: some View {
        CorvCard(title: "Paquetes", systemImage: "bandage") {
            VStack(alignment: .leading, spacing: 12) {
                if engine.packages.isEmpty {
                    Text("Sin paquetes. Importa un .corvpatch.")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkFaint)
                } else {
                    ForEach(Array(engine.packages.enumerated()), id: \.element.id) { pair in
                        packageRow(pair.element)
                        if pair.offset < engine.packages.count - 1 {
                            Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 50)
                        }
                    }
                }

                HStack(spacing: 8) {
                    Button("Importar…") { showingImporter = true }
                        .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
                    Button("Restaurar todo") { engine.restoreAll() }
                        .buttonStyle(CorvButtonStyle(kind: .danger, compact: true))
                }

                if let busy = engine.busy {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.ink).scaleEffect(0.85)
                        Text(busy).font(Theme.captionFont).foregroundStyle(Theme.inkSoft)
                    }
                }
            }
        }
    }

    private func packageRow(_ pkg: PatchPackage) -> some View {
        CorvRow(icon: "shippingbox.fill", title: pkg.name,
                subtitle: "\(pkg.rules.count) reglas · \(pkg.targetBundleID)") {
            Button("Aplicar") { engine.apply(pkg) }
                .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
                .disabled(engine.busy != nil)
        }
    }

    // MARK: Respaldos

    private var backupCenter: some View {
        CorvCard(title: "Backup Center", systemImage: "clock.arrow.circlepath") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Instantáneas")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.inkFaint)
                    Spacer()
                    Text("\(engine.snapshots.count) · \(bytes(engine.backups.storageUsage()))")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.inkFaint)
                }
                if engine.snapshots.isEmpty {
                    Text("Aún no hay instantáneas: cada escritura crea una.")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkFaint)
                } else {
                    ForEach(engine.snapshots.prefix(6)) { s in
                        CorvRow(icon: "clock.fill", title: s.label,
                                subtitle: "\(s.bundleID) · \(s.entries.count) archivos · \(bytes(s.totalBytes))") {
                            Button("Borrar") {
                                engine.backups.delete(s)
                                engine.snapshots = engine.backups.snapshots()
                            }
                            .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
                        }
                    }
                }
            }
        }
    }

    // MARK: Preferencias

    private var preferences: some View {
        CorvCard(title: "Ajustes", systemImage: "switch.2") {
            VStack(alignment: .leading, spacing: 4) {
                toggleRow("Respaldo automático antes de escribir", isOn: $cfg.autoBackup)
                Rectangle().fill(Theme.hairline).frame(height: 1)
                toggleRow("Verificar SHA-256 de los archivos del paquete", isOn: $cfg.verifyHashes)
                Rectangle().fill(Theme.hairline).frame(height: 1)
                toggleRow("Quitar la entrada de fileinfo al reemplazar bundles", isOn: $cfg.dropFileinfo)
                Rectangle().fill(Theme.hairline).frame(height: 1)
                toggleRow("Avisar que hay que reiniciar el juego", isOn: $cfg.notifyRestart)
                Rectangle().fill(Theme.hairline).frame(height: 1)

                HStack {
                    Text("Color secundario")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Text(cfg.secondaryHex)
                        .font(Theme.monoFont)
                        .foregroundStyle(Theme.ink)
                    Circle()
                        .fill(Theme.ink)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().stroke(Theme.hairlineStrong, lineWidth: 1))
                }
                .padding(.vertical, 10)

                if let t = engine.target {
                    Button {
                        do { _ = try engine.config.exportConfig(of: t) { engine.note($0) } }
                        catch { engine.note("export falló: \(error.localizedDescription)") }
                    } label: {
                        Label("Exportar config…", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
                }
            }
        }
    }

    private func toggleRow(_ label: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(label)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .tint(Theme.ink)
        .padding(.vertical, 8)
    }

    // MARK: Registro

    private var logSection: some View {
        CorvCard(title: "Registro", systemImage: "text.alignleft") {
            VStack(alignment: .leading, spacing: 10) {
                Text(engine.log.first ?? "—")
                    .font(Theme.monoFont)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(3)
                Button("Ver todo") { showingLog = true }
                    .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
            }
        }
    }

    private func bytes(_ n: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file)
    }
}

struct LogSheet: View {
    @EnvironmentObject private var engine: AppEngine
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(engine.log, id: \.self) { line in
                Text(line)
                    .font(Theme.monoFont)
                    .foregroundStyle(Theme.ink)
                    .listRowBackground(Theme.surface)
            }
            .listStyle(.plain)
            .background(Theme.surfaceAlt)
            .navigationTitle("Registro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cerrar") { dismiss() }
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }
}
