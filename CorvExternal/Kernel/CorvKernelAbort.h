//
//  CorvKernelAbort.h — parada controlada del kexploit sin matar la app
//
//  El port público de DarkSword aborta con exit() en cada fallo (macro FAILURE).
//  Dentro de una app firmada con certificado eso cierra el proceso de golpe: el
//  usuario ve un crash y no hay forma de reportar nada. Aquí ese macro llama a
//  corv_kexec_fail(), que:
//
//    1. guarda el código y la línea donde falló la cadena,
//    2. suelta los hilos de carrera (free_thread) para que no queden girando,
//    3. termina SÓLO el hilo del exploit con pthread_exit.
//
//  El hilo que llamó (Swift) recibe el código por corv_kernel_escape() y la app
//  sigue viva, con el estado en Settings.
//
#ifndef CORV_KERNEL_ABORT_H
#define CORV_KERNEL_ABORT_H

#include <stdbool.h>

/// Código reservado para un fallo de lectura/escritura del kernel (kaddr inválida).
#define CORV_KEXEC_ERR_KADDR (-99)

/// 0 = en curso / sin fallo. >0 = FAILURE(c) del exploit. <0 = códigos propios.
extern volatile int corv_kexec_state;

/// Se pone a true en cuanto se pide la parada; los bucles del port lo consultan.
extern volatile bool corv_kexec_should_stop;

/// Nunca vuelve: marca el fallo y hace pthread_exit() en el hilo actual.
void corv_kexec_fail(int code, const char *fn, int line) __attribute__((noreturn));

/// true si la cadena ya pidió parar (fallo o cancelación).
bool corv_kexec_aborting(void);

/// Deja el estado listo para un nuevo intento (no resetea el kernel ya tocado).
void corv_kexec_reset(void);

#endif /* CORV_KERNEL_ABORT_H */
