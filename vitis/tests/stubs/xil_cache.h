#ifndef XIL_CACHE_H
#define XIL_CACHE_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de AMD/Xilinx */
#include "xil_types.h"

static inline void Xil_DCacheFlushRange(INTPTR adr, u32 len) {
    (void)adr;
    (void)len;
}

static inline void Xil_DCacheInvalidateRange(INTPTR adr, u32 len) {
    (void)adr;
    (void)len;
}

#endif
