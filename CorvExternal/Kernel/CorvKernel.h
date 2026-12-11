//
//  CorvKernel.h — puente entre Swift y los tres backends de acceso
//
//  Qué hace: levanta el acceso a los contenedores ajenos sin jailbreak, en este
//  orden (el mismo de la app de referencia 3106):
//
//    1. bad_query   — SPI de MobileContainerManager, class 13 + traversal.
//                     iOS 26.0 – 26.6.1. Sin entitlements.
//    2. worse_query — App Group propio + symlink de Library/Caches.
//                     iOS 26.0 – 26.7.2 / 27.0 – 27.2, requiere App Group firmado.
//    3. lookup      — class 2 por bundle id + container_object_sandbox_extension_activate.
//                     iOS 26.x; en un móvil sin entitlement sólo devuelve lo propio.
//    4. darksword   — kexploit (kread/kwrite) + sandbox_escape.
//                     Sólo iOS 17.0 – 26.0.x por tabla de offsets.
//
//  Qué NO hace: no lanza procesos auxiliares ni toca el contenedor de Free Fire.
//  Sólo levanta el acceso; el barrido lo hace ContainerLocator como siempre.
//
//  Los códigos de abajo son el contrato con Swift (KernelStatus en
//  Core/KernelSupport.swift): si cambia uno, cambia el otro.
//
#ifndef CORV_KERNEL_H
#define CORV_KERNEL_H

#include "MCMQuery.h"   // CORV_MCM_ERR_* (-11…-19) viven ahí

#define CORV_KERNEL_OK             0   // acceso operativo (ver corv_kernel_backend)
#define CORV_KERNEL_ERR_OS       (-1)  // iOS fuera de la tabla del kernel
#define CORV_KERNEL_ERR_CPU      (-2)  // A10 + iOS 17: la cadena se cuelga
#define CORV_KERNEL_ERR_BUSY     (-3)  // ya hay una ejecución en curso
#define CORV_KERNEL_ERR_THREAD   (-4)  // pthread_create falló
#define CORV_KERNEL_ERR_CHAIN    (-5)  // la cadena devolvió fallo
#define CORV_KERNEL_ERR_ABORT    (-6)  // FAILURE() dentro del port (ver __FUNCTION__)
#define CORV_KERNEL_ERR_SELF     (-7)  // proc_self() nulo tras la cadena
#define CORV_KERNEL_ERR_SANDBOX  (-8)  // sandbox_escape() no verificó escritura
#define CORV_KERNEL_ERR_FS       (-9)  // el barrido de contenedores sigue vacío
#define CORV_KERNEL_ERR_RETRY   (-10)  // la cadena ya se ejecutó: reinicia la app

// Atajos con el nombre del kernel para no obligar a Swift a importar MCMQuery.h.
#define CORV_KERNEL_ERR_MCM_LIB      CORV_MCM_ERR_LIB      // -11
#define CORV_KERNEL_ERR_MCM_SYMS     CORV_MCM_ERR_SYMS     // -12
#define CORV_KERNEL_ERR_MCM_QUERY    CORV_MCM_ERR_QUERY    // -13
#define CORV_KERNEL_ERR_MCM_DENIED   CORV_MCM_ERR_DENIED   // -14
#define CORV_KERNEL_ERR_MCM_TOKEN    CORV_MCM_ERR_TOKEN    // -15
#define CORV_KERNEL_ERR_MCM_CONSUME  CORV_MCM_ERR_CONSUME  // -16
#define CORV_KERNEL_ERR_MCM_FS       CORV_MCM_ERR_FS       // -17
#define CORV_KERNEL_ERR_MCM_GROUP    CORV_MCM_ERR_GROUP    // -18
#define CORV_KERNEL_ERR_MCM_NOAPI    CORV_MCM_ERR_NOAPI    // -19

/// Bloqueante (segundos en el peor caso). Devuelve uno de los códigos de arriba.
/// Llamar SIEMPRE fuera del hilo principal.
int corv_kernel_escape(void);

/// Último resultado de corv_kernel_escape() (0 antes del primer intento).
int corv_kernel_status(void);

/// 1 si esta versión tiene algún backend posible (MCM o tabla de offsets).
int corv_kernel_supported(void);

/// "bad_query" | "worse_query" | "lookup" | "darksword" | "sandbox" | "—"
const char *corv_kernel_backend(void);

/// App Group firmado (lo que pelea worse_query) o "—".
const char *corv_kernel_app_group(void);

/// Ruta directa al contenedor del objetivo cuando el acceso vino por lookup
/// (sin listar el árbol entero). "—" si el acceso fue por extensión de árbol.
const char *corv_kernel_hint_path(void);

/// Entradas visibles en .../Containers/Data/Application (-1 si no se pudo abrir).
int corv_kernel_container_count(void);

/// Texto del último intento, para el registro y la tarjeta de Settings.
const char *corv_kernel_diagnostic(void);

/// Modelo + versión + familia de CPU, disponible antes de ejecutar nada.
const char *corv_kernel_device_summary(void);

#endif /* CORV_KERNEL_H */
