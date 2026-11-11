#ifndef SLEEP_H
#define SLEEP_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de AMD/Xilinx */
static inline void usleep(unsigned long useconds) {
    (void)useconds;
}

static inline void sleep(unsigned int seconds) {
    (void)seconds;
}

#endif
