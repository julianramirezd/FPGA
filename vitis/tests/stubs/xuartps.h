#ifndef XUARTPS_H
#define XUARTPS_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de AMD/Xilinx */
#include "xil_types.h"

#define STDIN_BASEADDRESS 0xE0000000U
#define XUARTPS_FIFO_OFFSET 0x30U

static inline int XUartPs_IsReceiveData(u32 BaseAddress) {
    (void)BaseAddress;
    return 0;
}

static inline u32 XUartPs_ReadReg(u32 BaseAddress, u32 RegOffset) {
    (void)BaseAddress;
    (void)RegOffset;
    return 0;
}

#endif
