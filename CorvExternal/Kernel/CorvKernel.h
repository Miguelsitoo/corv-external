//
//  CorvKernel.h — puente entre Swift y la cadena DarkSword
//
//  Qué hace: ejecuta el kexploit (kread/kwrite) + sandbox_escape sobre el propio
//  proceso, en un hilo aparte, para que la app pueda leer
//  /private/var/mobile/Containers/Data/Application sin entitlements ni jailbreak.
//
//  Qué NO hace: no pide platform-application, no lanza un proceso auxiliar y no
//  toca el contenedor de Free Fire. Sólo levanta el acceso; el barrido lo hace
//  ContainerLocator como siempre.
//
//  Los códigos de abajo son el contrato con Swift (KernelStatus en
//  Core/KernelBridge.swift): si cambia uno, cambia el otro.
//
#ifndef CORV_KERNEL_H
#define CORV_KERNEL_H

#define CORV_KERNEL_OK             0   // kread/kwrite + sandbox escape operativos
#define CORV_KERNEL_ERR_OS       (-1)  // iOS fuera de la tabla (17.0 – 26.0.x)
#define CORV_KERNEL_ERR_CPU      (-2)  // A10 + iOS 17: la cadena se cuelga
#define CORV_KERNEL_ERR_BUSY     (-3)  // ya hay una ejecución en curso
#define CORV_KERNEL_ERR_THREAD   (-4)  // pthread_create falló
#define CORV_KERNEL_ERR_CHAIN    (-5)  // la cadena devolvió fallo
#define CORV_KERNEL_ERR_ABORT    (-6)  // FAILURE() dentro del port (ver __FUNCTION__)
#define CORV_KERNEL_ERR_SELF     (-7)  // proc_self() nulo tras la cadena
#define CORV_KERNEL_ERR_SANDBOX  (-8)  // sandbox_escape() no verificó escritura
#define CORV_KERNEL_ERR_FS       (-9)  // el barrido de contenedores sigue vacío
#define CORV_KERNEL_ERR_RETRY   (-10)  // la cadena ya se ejecutó: hace falta reiniciar la app

/// Bloqueante (segundos). Devuelve uno de los códigos de arriba.
/// Llamar SIEMPRE fuera del hilo principal.
int corv_kernel_escape(void);

/// Último resultado de corv_kernel_escape() (0 antes del primer intento).
int corv_kernel_status(void);

/// 1 si esta versión/CPU está en la tabla de offsets, 0 si no.
int corv_kernel_supported(void);

/// Entradas visibles en .../Containers/Data/Application (-1 si no se pudo abrir).
int corv_kernel_container_count(void);

/// Texto del último intento, para el registro y la tarjeta de Settings.
const char *corv_kernel_diagnostic(void);

/// Modelo + versión + familia de CPU, disponible antes de ejecutar nada.
const char *corv_kernel_device_summary(void);

#endif /* CORV_KERNEL_H */
