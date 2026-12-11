//
//  KernelSupport.swift — contrato Swift con CorvKernel (Kernel/CorvKernel.h)
//
//  El acceso corre en C/ObjC porque la cadena entera (SPI de contenedores,
//  offsets, kread/kwrite, sandbox escape) es código de sistema. Aquí sólo vive:
//
//    · el espejo de los códigos de retorno (KernelStatus),
//    · un lanzador que ejecuta el intento FUERA del hilo principal y devuelve el
//      reporte cuando termina, con el backend que ganó.
//
//  Regla: nunca llamar a corv_kernel_escape() desde el hilo de UI.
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
    // Backends de usuario (MCMQuery.h)
    case mcmLibrary         = -11
    case mcmSymbols         = -12
    case mcmQuery           = -13
    case mcmDenied          = -14
    case mcmToken           = -15
    case mcmConsume         = -16
    case mcmVerify          = -17
    case mcmNoGroup         = -18
    case mcmNoAPI           = -19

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
        case .mcmLibrary:        return "sin dylib"
        case .mcmSymbols:        return "sin SPI"
        case .mcmQuery:          return "query"
        case .mcmDenied:         return "denegado"
        case .mcmToken:          return "sin token"
        case .mcmConsume:        return "consume"
        case .mcmVerify:         return "sin efecto"
        case .mcmNoGroup:        return "sin App Group"
        case .mcmNoAPI:          return "sin API"
        }
    }

    /// Explicación de una línea para el registro.
    var detail: String {
        switch self {
        case .ok:
            return "acceso a contenedores ajenos operativo"
        case .unsupportedOS:
            return "la tabla de offsets cubre iOS 17.0 – 26.0.x; en 26.1+ manda bad_query"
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
            return "la cadena de kernel ya tocó este proceso: reinicia la app para reintentar"
        case .mcmLibrary:
            return "no se pudo cargar libsystem_containermanager.dylib"
        case .mcmSymbols:
            return "esta versión no expone todos los símbolos de container_query_*"
        case .mcmQuery:
            return "container_query_create() falló"
        case .mcmDenied:
            return "el daemon rechazó la query (revisa el mensaje del registro)"
        case .mcmToken:
            return "el resultado no traía sandbox token"
        case .mcmConsume:
            return "sandbox_extension_consume rechazó la extensión"
        case .mcmVerify:
            return "la extensión se consumió pero el árbol de contenedores sigue ilegible"
        case .mcmNoGroup:
            return "worse_query necesita un App Group firmado (AltStore/SideStore/Sideloadly)"
        case .mcmNoAPI:
            return "la dylib no expone la query en esta versión"
        }
    }

    /// Nombre del backend que corresponde al código.
    var backendHint: String {
        switch self {
        case .ok:            return "auto"
        case .unsupportedOS, .unsupportedCPU, .retryNeeded,
             .chainFailure, .aborted, .noSelfProc, .sandboxFailure,
             .filesystemBlocked, .threadFailure, .busy:
            return "darksword"
        default:
            return "bad_query"
        }
    }
}

/// Resultado de un intento completo.
struct KernelReport: Equatable {
    let status: KernelStatus
    let diagnostic: String
    let summary: String
    let backend: String
    let containers: Int
    /// Ruta directa al contenedor del objetivo cuando el acceso vino por lookup.
    let hintPath: String
}

enum KernelRunner {

    /// Modelo · iOS · CPU. Se puede leer antes de ejecutar la cadena.
    static func summary() -> String {
        String(cString: corv_kernel_device_summary())
    }

    /// 1 = esta versión tiene algún backend posible (MCM o tabla de offsets).
    static func supported() -> Bool {
        corv_kernel_supported() != 0
    }

    /// App Group firmado (lo que necesita worse_query) o "—".
    static func appGroup() -> String {
        String(cString: corv_kernel_app_group())
    }

    /// Ruta directa al contenedor del objetivo (lookup) o "—".
    static func hintPath() -> String {
        String(cString: corv_kernel_hint_path())
    }

    /// Ejecuta el intento en una cola global (nunca en el hilo de UI ni en el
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
                    backend: String(cString: corv_kernel_backend()),
                    containers: Int(corv_kernel_container_count()),
                    hintPath: String(cString: corv_kernel_hint_path())
                )
                continuation.resume(returning: report)
            }
        }
    }
}
