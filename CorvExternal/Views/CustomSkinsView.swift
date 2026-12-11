//
//  CustomSkinsView.swift — apartado 2: Custom
//
//  Paquetes propios (.corvpatch / .corvcfg). El importador es el mismo motor que usa
//  Settings; aquí se explica el formato y se importa sin salir del apartado.
//
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CustomSkinsView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var showingImporter = false
    @State private var copied = false

    private let spec = """
    .corvpatch (ZIP)
      manifest.json   → id, name, targetBundleID, rules[…]
      payload/…       → archivos que se escriben

    Reglas: replace · add · delete · plistSet · plistRemove · fileinfoDrop
    """

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    CorvScreenHeader(overline: "Corv External", title: "Custom",
                                     subtitle: "Paquetes y overrides propios") {
                        Button {
                            showingImporter = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(Theme.ink))
                        }
                        .buttonStyle(.plain)
                    }

                    summary

                    if engine.packages.isEmpty {
                        CorvCard {
                            VStack(spacing: 14) {
                                Image(systemName: "shippingbox")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .frame(width: 56, height: 56)
                                    .background(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(Theme.surfaceSunken)
                                    )
                                Text("Sin paquetes todavía")
                                    .font(Theme.headFont)
                                    .foregroundStyle(Theme.ink)
                                Text("Importa un .corvpatch o un .corvcfg y aparecerá aquí, listo para aplicar sobre el contenedor objetivo.")
                                    .font(Theme.bodyFont)
                                    .foregroundStyle(Theme.inkSoft)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                Button("Importar paquete…") { showingImporter = true }
                                    .buttonStyle(CorvButtonStyle(kind: .primary))
                                    .padding(.horizontal, 24)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                    } else {
                        CorvSectionHeader(text: "Paquetes", trailing: "\(engine.packages.count)")
                        CorvCard {
                            VStack(spacing: 12) {
                                ForEach(Array(engine.packages.enumerated()), id: \.element.id) { pair in
                                    packageRow(pair.element)
                                    if pair.offset < engine.packages.count - 1 {
                                        Rectangle().fill(Theme.hairline)
                                            .frame(height: 1).padding(.leading, 50)
                                    }
                                }
                            }
                        }
                    }

                    CorvSectionHeader(text: "Formato")
                    CorvCard(title: "Estructura del paquete", systemImage: "doc.text") {
                        Text(spec)
                            .font(Theme.monoFont)
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            UIPasteboard.general.string = spec
                            copied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
                        } label: {
                            Label(copied ? "Copiado" : "Copiar formato",
                                  systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(CorvButtonStyle(kind: .secondary, compact: true))
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(CorvScreenBackground())
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: [.data, .zip, .folder],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    for u in urls { engine.importPatch(from: u) }
                }
            }
        }
    }

    private var summary: some View {
        CorvCard {
            HStack(spacing: 0) {
                CorvStat(value: "\(engine.packages.count)", label: "paquetes")
                Rectangle().fill(Theme.hairline).frame(width: 1, height: 34)
                    .padding(.horizontal, 14)
                CorvStat(value: "\(engine.projects.filter(\.active).count)", label: "aplicados")
                Rectangle().fill(Theme.hairline).frame(width: 1, height: 34)
                    .padding(.horizontal, 14)
                CorvStat(value: "\(engine.snapshots.count)", label: "respaldos")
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
}
