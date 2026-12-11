//
//  CorvKernelAbort.m — implementación de la parada controlada
//
//  Los símbolos goSync / raceSync / freeThreadStart viven en
//  kexploit/kexploit_opa334.m (globals del port, no static). free_thread es el
//  ÚNICO hilo que sobrevive a un fallo; los demás mueren con pthread_exit en el
//  punto exacto donde el port llamaba exit().
//
#import "CorvKernelAbort.h"

#include <pthread.h>
#include <stdio.h>
#include <stdint.h>

// Globals del kexploit (kexploit/kexploit_opa334.m)
extern volatile uint8_t goSync;
extern volatile uint8_t raceSync;
extern volatile uint8_t freeThreadStart;

volatile int corv_kexec_state = 0;
volatile bool corv_kexec_should_stop = false;

bool corv_kexec_aborting(void) {
    return corv_kexec_should_stop;
}

void corv_kexec_fail(int code, const char *fn, int line) {
    if (corv_kexec_state == 0) {
        corv_kexec_state = (code == 0) ? -1 : code;
    }
    corv_kexec_should_stop = true;

    // Desbloquea free_thread: con freeThreadStart=1 sale del primer spin, con
    // goSync=1 entra al bucle y con raceSync=0 no espera a nadie. Las guardas
    // que se añadieron a ese hilo lo sacan en la siguiente comprobación.
    freeThreadStart = 1;
    goSync = 1;
    raceSync = 0;

    fprintf(stderr, "[corv] kexec abort code=%d at %s:%d\n",
            code, fn ? fn : "?", line);
    fflush(stderr);

    // Sólo muere este hilo: el proceso, la UI y el hilo de Swift siguen vivos.
    pthread_exit(NULL);
}

void corv_kexec_reset(void) {
    corv_kexec_state = 0;
    corv_kexec_should_stop = false;
    // El port no reinicia estos globals entre intentos; sin esto un segundo
    // intento arrancaría con free_thread ya desbloqueado.
    freeThreadStart = 0;
    goSync = 0;
    raceSync = 0;
}
