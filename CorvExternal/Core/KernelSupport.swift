//
//  KernelSupport.swift — contrato Swift con CorvKernel (Kernel/CorvKernel.h)
//
//  El bypass corre en C/ObjC porque la cadena entera (offsets, kread/kwrite,
//  sandbox escape) es código de kernel. Aquí sólo vive:
//
//    · el espejo de los códigos de retorno (KernelStatus),
//    · un lanzador que ejecuta la cadena FUERA del hilo principal y devuelve el
//      reporte cuando termina.
//
//  Regla: nunca llamar a corv_kernel_escape() desde el hilo de UI. Bloquea
//  segundos, asigna memoria y puede tardar en el camino de A18.
//
import Foundation

/// Espejo exacto de los #define de CorvKernel.h. Si cambia uno, cambia el otro.
enum KernelStatus: Int32, Equatable {
    case ok                 = 0
    case unsupportedOS      = -1
    case unsupportedCPU     = -2
    case busy               = -3
    case threadFailure      = -4
    case chainFailure       = -5
    case aborted            = -6
    case noSelfProc         = -7
    case sandboxFailure     = -8
    case filesystemBlocked  = -9
    case retryNeeded        = -10

    var isOK: Bool { self == .ok }

    /// Etiqueta corta para la píldora de estado.
    var label: String {
        switch self {
        case .ok:                return "activo"
        case .unsupportedOS:     return "sin offsets"
        case .unsupportedCPU:    return "A10 + iOS 17"
        case .busy:              return "en curso"
        case .threadFailure:     return "sin hilo"
        case .chainFailure:      return "cadena falló"
        case .aborted:           return "abortada"
        case .noSelfProc:        return "sin proc"
        case .sandboxFailure:    return "sandbox"
        case .filesystemBlocked: return "sin efecto"
        case .retryNeeded:       return "reinicia"
        }
    }

    /// Explicación de una línea para el registro.
    var detail: String {
        switch self {
        case .ok:
            return "kread/kwrite y sandbox escape operativos"
        case .unsupportedOS:
            return "la tabla de offsets cubre iOS 17.0 – 26.0.x"
        case .unsupportedCPU:
            return "en A10 con iOS 17 la cadena se cuelga: se rechaza antes de tocarla"
        case .busy:
            return "ya había una ejecución en curso"
        case .threadFailure:
            return "pthread_create falló"
        case .chainFailure:
            return "la cadena devolvió fallo antes de dejar kread/kwrite"
        case .aborted:
            return "el port se detuvo solo (FAILURE) sin matar la app"
        case .noSelfProc:
            return "proc_self() nulo después de la cadena"
        case .sandboxFailure:
            return "sandbox_escape no pudo verificar escritura en /var/mobile"
        case .filesystemBlocked:
            return "el escape no cambió nada: Data/Application sigue sin listarse"
        case .retryNeeded:
            return "la cadena ya tocó el kernel en este proceso: reinicia la app para reintentar"
        }
    }
}

/// Resultado de un intento completo.
struct KernelReport: Equatable {
    let status: KernelStatus
    let diagnostic: String
    let summary: String
    let containers: Int
}

enum KernelRunner {

    /// Modelo · iOS · CPU. Se puede leer antes de ejecutar la cadena.
    static func summary() -> String {
        String(cString: corv_kernel_device_summary())
    }

    /// 1 = esta versión está en la tabla.
    static func supported() -> Bool {
        corv_kernel_supported() != 0
    }

    /// Ejecuta la cadena en una cola global (nunca en el hilo de UI ni en el
    /// pool cooperativo de Swift) y espera el reporte.
    static func run() async -> KernelReport {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let raw = corv_kernel_escape()
                let status = KernelStatus(rawValue: raw) ?? .chainFailure
                let report = KernelReport(
                    status: status,
                    diagnostic: String(cString: corv_kernel_diagnostic()),
                    summary: String(cString: corv_kernel_device_summary()),
                    containers: Int(corv_kernel_container_count())
                )
                continuation.resume(returning: report)
            }
        }
    }
}
