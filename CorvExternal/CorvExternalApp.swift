//
//  CorvExternalApp.swift
//  Corv External — iOS container patch tool (skin changer / feature toggles)
//
//  Mismo método de acceso a contenedores que la app de referencia 3106:
//   - se enumeran /var/mobile/Containers/Data/Application/* y se lee
//     .com.apple.mobile_container_manager.metadata.plist -> MCMMetadataIdentifier (bundle id)
//   - se completan los grupos (containerURLForSecurityApplicationGroupIdentifier)
//   - requiere instalación con acceso de fichero fuera del sandbox (TrollStore /
//     platform-application): sin eso, el sistema no deja leer contenedores ajenos.
//
import SwiftUI

@main
struct CorvExternalApp: App {
    @StateObject private var engine = AppEngine()
    @State private var importedPackage: URL?

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(engine)
                .preferredColorScheme(.light)          // primario blanco
                .tint(Theme.ink)
                .onOpenURL { url in
                    // corvexternal://import?file=...  |  .corvpatch / .corvcfg abiertos desde Archivos
                    engine.handleIncoming(url)
                }
        }
    }
}
