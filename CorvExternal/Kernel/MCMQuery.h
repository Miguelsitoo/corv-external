//
//  MCMQuery.h — acceso a contenedores ajenos por la SPI de MobileContainerManager
//
//  Los dos vectores de usuario que usa la app de referencia 3106:
//
//    · bad_query  — class 13 (MCMSharedSystemDataContainer) + el SystemGroup de
//                   MobileGestalt + `container_query_operation_set_part_domain`
//                   con recorrido `../../../../../../../..` delante de la ruta
//                   objetivo. El daemon resuelve el part-domain sin validar el
//                   salto y firma una extensión de sandbox read-write para la
//                   ruta que le pidas. No necesita App Group ni entitlement.
//                   Rango real: iOS 26.0 – 26.6.1 (parcheado en 26.7 / 27.x).
//
//    · worse_query — class 7 (App Group propio) + `Library/Caches` sustituido
//                   por un symlink a la ruta objetivo. El daemon resuelve el
//                   symlink y firma la extensión para el destino sin comprobar
//                   que siga dentro del contenedor. Necesita un App Group
//                   firmado (AltStore/SideStore/Sideloadly o App ID explícito),
//                   por eso en GBox normalmente no está disponible.
//
//  Ambos devuelven un handle de `sandbox_extension_consume`. El handle se queda
//  vivo durante toda la vida del proceso: liberarlo cierra el acceso.
//
#ifndef CORV_MCMQUERY_H
#define CORV_MCMQUERY_H

// Códigos propios (negativos y fuera del rango de CorvKernel.h -1…-10).
#define CORV_MCM_OK             0
#define CORV_MCM_ERR_LIB      (-11)  // no se pudo dlopen libsystem_containermanager
#define CORV_MCM_ERR_SYMS     (-12)  // faltan símbolos de la SPI en esta versión
#define CORV_MCM_ERR_QUERY    (-13)  // container_query_create() falló
#define CORV_MCM_ERR_DENIED   (-14)  // el daemon no devolvió resultado (rechazado)
#define CORV_MCM_ERR_TOKEN    (-15)  // el resultado no traía sandbox token
#define CORV_MCM_ERR_CONSUME  (-16)  // sandbox_extension_consume() rechazó el token
#define CORV_MCM_ERR_FS       (-17)  // extensión consumida pero el árbol sigue ilegible
#define CORV_MCM_ERR_GROUP    (-18)  // worse_query sin App Group firmado
#define CORV_MCM_ERR_NOAPI    (-19)  // la dylib no expone la query (versión ajena)

/// 1 si la SPI se puede cargar en este proceso (no consume tokens).
/// Barato: dlopen + dlsym, sin XPC. Se puede llamar desde el hilo principal.
int corv_mcm_available(void);

/// Intenta bad_query y, si falla, worse_query. Deja las extensiones consumidas
/// y verifica abriendo .../Containers/Data/Application.
/// Devuelve CORV_MCM_OK o uno de los códigos de arriba. Bloqueante (XPC).
int corv_mcm_escape(void);

/// Último resultado de corv_mcm_escape() (CORV_MCM_OK antes del primer intento).
int corv_mcm_status(void);

/// "bad_query" | "worse_query" | "lookup" | "—"
const char *corv_mcm_backend(void);

/// App Group firmado (para worse_query) o "—" si no hay ninguno.
const char *corv_mcm_group_name(void);

/// Busca el contenedor de `identifier` (class 2), consume/activa su extensión y
/// deja la ruta real en corv_mcm_lookup_path(). Es el tercer vector de 3106.
int corv_mcm_lookup_app(const char *identifier);

/// Ruta del último contenedor abierto por lookup ("—" si no hay).
const char *corv_mcm_lookup_path(void);

/// 1 si la ruta del lookup está abierta de verdad (acceso efectivo).
int corv_mcm_target_ready(void);

/// Texto del último intento (estrategia ganadora, errno, mensaje del daemon).
const char *corv_mcm_diagnostic(void);

/// Cuenta las entradas de .../Containers/Data/Application (-1 si no se pudo abrir).
int corv_mcm_container_count(void);

#endif /* CORV_MCMQUERY_H */
