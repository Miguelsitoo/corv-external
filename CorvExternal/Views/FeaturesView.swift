//
//  FeaturesView.swift — apartado 1: Features
//
//  Panel de estado del objetivo + los módulos reales de la app. Cada fila lleva su
//  acción cuando la tiene: aplicar el paquete cargado, restaurar originales o
//  exportar la configuración del contenedor.
//
import SwiftUI

struct FeatureItem: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let ready: Bool
    let badge: String?
}

struct FeaturesView: View {
    @EnvironmentObject private var engine: AppEngine
    @State private var inlineNote: String = "Aquí se irán agregando las funciones nuevas."

    private var modules: [FeatureItem] {
        [
            FeatureItem(id: "core.kernel", title: "Acceso al contenedor",
                        subtitle: engine.kernelStatus?.isOK == true
                            ? "Backend \(engine.kernelBackend) · lectura fuera del sandbox"
                            : "bad_query · worse_query · kernel · sin jailbreak",
                        icon: "cpu", ready: engine.kernelStatus?.isOK == true,
                        badge: engine.kernelStatus?.label),
            FeatureItem(id: "core.apply", title: "Aplicar parche",
                        subtitle: "Escribe las reglas del paquete en el contenedor objetivo",
                        icon: "arrow.down.doc.fill", ready: true,
                        badge: engine.packages.isEmpty ? nil : "\(engine.packages.count)"),
            FeatureItem(id: "core.restore", title: "Restaurar originales",
                        subtitle: "Devuelve cada archivo a su estado previo",
                        icon: "arrow.uturn.backward", ready: true, badge: nil),
            FeatureItem(id: "skin.alok", title: "Skin changer · Alok",
                        subtitle: "Catálogo real del contenedor y escritura por ranura",
                        icon: "tshirt.fill", ready: true, badge: nil),
            FeatureItem(id: "cfg.export", title: "Exportar config",
                        subtitle: "Empaqueta los Preferences del app objetivo",
                        icon: "square.and.arrow.up", ready: true, badge: nil),
            FeatureItem(id: "soon", title: "Próximas funciones",
                        subtitle: "El módulo queda preparado para nuevas entradas",
                        icon: "plus.circle.dashed", ready: false, badge: nil)
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    CorvScreenHeader(overline: "Corv External", title: "Features",
                                     subtitle: "Estado del objetivo y módulos activos")

                    hero

                    CorvSectionHeader(text: "Módulos", trailing: "\(modules.filter(\.ready).count) activos")
                    CorvCard {
                        VStack(spacing: 12) {
                            ForEach(Array(modules.enumerated()), id: \.element.id) { pair in
                                moduleRow(pair.element)
                                if pair.offset < modules.count - 1 {
                                    Rectangle()
                                        .fill(Theme.hairline)
                                        .frame(height: 1)
                                        .padding(.leading, 50)
                                }
                            }
                        }
                    }

                    CorvSectionHeader(text: "Notas")
                    CorvCard(systemImage: "info.circle") {
                        Text(inlineNote)
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(CorvScreenBackground())
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "bird.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text("Objetivo")
                        .font(Theme.overlineFont)
                        .tracking(1.4)
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text(engine.selectedBundleID)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
                statusPill
            }

            Text(engine.target?.dataURL.path ?? "Sin contenedor visible: revisa Settings")
                .font(Theme.monoFont)
                .foregroundStyle(Color.white.opacity(engine.target == nil ? 0.85 : 0.5))
                .lineLimit(2)
                .truncationMode(.middle)

            HStack(spacing: 8) {
                Button {
                    if let pkg = engine.packages.first { engine.apply(pkg) }
                    else { engine.note("no hay paquetes .corvpatch cargados") }
                } label: {
                    Label("Aplicar", systemImage: "play.fill")
                }
                .buttonStyle(WhitePillStyle(filled: true))
                .disabled(engine.busy != nil)

                Button {
                    engine.restoreAll()
                } label: {
                    Label("Restaurar", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(WhitePillStyle(filled: false))
                .disabled(engine.busy != nil)
            }

            if engine.target == nil {
                // Sin contenedor visible la app no sirve de nada: el acceso se
                // pide aquí mismo, no escondido en Settings.
                Button {
                    engine.startKernelEscape(force: true)
                } label: {
                    Label(engine.kernelBusy ? "Cadena en curso…" : "Activar acceso",
                          systemImage: "cpu")
                }
                .buttonStyle(WhitePillStyle(filled: false))
                .disabled(engine.kernelBusy || !engine.kernelSupported || engine.kernelStatus == .retryNeeded)
            }

            if let busy = engine.busy {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(0.8)
                    Text(busy)
                        .font(Theme.captionFont)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(colors: [Color(red: 0.086, green: 0.086, blue: 0.098),
                                            Color(red: 0.043, green: 0.043, blue: 0.051)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.20), radius: 20, x: 0, y: 10)
    }

    private var statusPill: some View {
        let ok = engine.target != nil
        let busy = engine.kernelBusy
        let text: String = ok ? "listo" : (busy ? "acceso…" : "sin acceso")
        let tint: Color = ok
            ? Color(red: 0.20, green: 0.78, blue: 0.44)
            : (busy ? Color.white.opacity(0.75) : Theme.accent)
        return HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.12)))
    }

    // MARK: Filas

    private func moduleRow(_ f: FeatureItem) -> some View {
        CorvRow(icon: f.icon, title: f.title, subtitle: f.subtitle,
                tint: f.ready ? Theme.ink : Theme.inkFaint,
                badge: f.badge) {
            if f.ready {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            } else {
                Image(systemName: "clock")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
    }
}

/// Píldora blanca para usar sobre el panel oscuro del hero.
private struct WhitePillStyle: ButtonStyle {
    var filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                Capsule().fill(filled ? Color.white : Color.white.opacity(0.10))
            )
            .foregroundStyle(filled ? Theme.ink : Color.white)
            .overlay(
                Capsule().stroke(filled ? .clear : Color.white.opacity(0.18), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
