#ifndef XIL_IO_H
#define XIL_IO_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de AMD/Xilinx */
#include "xil_types.h"

static inline void Xil_Out32(UINTPTR addr, u32 val) {
    (void)addr;
    (void)val;
}

static inline u32 Xil_In32(UINTPTR addr) {
    (void)addr;
    return 0;
}

#endif
