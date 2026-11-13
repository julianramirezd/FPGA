# Registro de Errores Intencionales (Huecos `<???>`)

Este documento registra de manera exhaustiva todos los huecos intencionales (`<???>`) dejados por los docentes en los archivos de apoyo, junto con su corrección y justificación técnica.

---

## 1. `vitis/baremetal/main_baremetal.c`

1. **Línea 42:**
   - **Hueco original:** `#define <???>                 2U`
   - **Corrección:** `#define FSM_MODE_LEFT         2U`
   - **Justificación:** La especificación de la FSM define el modo 2 como corrimiento a la izquierda (`LEFT`), completando la enumeración de modos (0: IDLE, 1: RIGHT, 2: LEFT, 3: VALUE, 4: FIFO/DMA).

2. **Línea 62:**
   - **Hueco original:** `<???>(FSM_CONTROL_BASEADDR + FSM_MODE_REG, mode);`
   - **Corrección:** `Xil_Out32(FSM_CONTROL_BASEADDR + FSM_MODE_REG, mode);`
   - **Justificación:** Se requiere la macro de escritura de 32 bits de Xilinx (`Xil_Out32`) para enviar el valor de modo al registro de control AXI-Lite en PL.

3. **Línea 67:**
   - **Hueco original:** `Xil_Out32(<???> + FSM_VALUE_REG, value);`
   - **Corrección:** `Xil_Out32(FSM_CONTROL_BASEADDR + FSM_VALUE_REG, value);`
   - **Justificación:** El registro `FSM_VALUE_REG` (offset 0x04) pertenece al periférico `RegisterControl_leds`, cuya dirección base en el mapa de memoria es `FSM_CONTROL_BASEADDR` (0x43C00000).

4. **Línea 155:**
   - **Hueco original:** `Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, <???>);`
   - **Corrección:** `Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RESET);`
   - **Justificación:** Para reiniciar el controlador DMA MM2S se debe escribir el bit de reset (`DMA_CR_RESET = 0x00000004`) en su registro de control `MM2S_DMACR`.

5. **Línea 237:**
   - **Hueco original:** `Xil_Out32(<???> + MM2S_DMASR, 0x00007000U);`
   - **Corrección:** `Xil_Out32(DMA_MM2S_BASE + MM2S_DMASR, 0x00007000U);`
   - **Justificación:** Se limpian los bits de interrupción y estado escribiendo '1' (bits [14:12]) en el registro de estado `MM2S_DMASR` en la base `DMA_MM2S_BASE` (0x40400000).

6. **Línea 242:**
   - **Hueco original:** `Xil_Out32(DMA_MM2S_BASE + <???>, DMA_CR_RUNSTOP);`
   - **Corrección:** `Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RUNSTOP);`
   - **Justificación:** Para arrancar el canal DMA MM2S se activa el bit Run/Stop (`DMA_CR_RUNSTOP = 0x00000001`) en su registro de control `MM2S_DMACR`.

7. **Línea 360:**
   - **Hueco original:** `fsm_set_mode(<???>);`
   - **Corrección:** `fsm_set_mode(FSM_MODE_RIGHT);`
   - **Justificación:** La opción '1' del menú de usuario por UART corresponde a activar el modo de desplazamiento hacia la derecha (`FSM_MODE_RIGHT`).

---

## 2. `vitis/freertos/main_freertos.c`

1. **Línea 74:**
   - **Hueco original:** `#define <???>                 4U`
   - **Corrección:** `#define FSM_MODE_FIFO         4U`
   - **Justificación:** Define el modo 4 donde la FSM consume datos desde el FIFO/AXI-Stream y los visualiza en los LEDs.

2. **Línea 136:**
   - **Hueco original:** `Xil_Out32(<???> + FSM_MODE_REG, mode);`
   - **Corrección:** `Xil_Out32(FSM_CONTROL_BASEADDR + FSM_MODE_REG, mode);`
   - **Justificación:** Se debe apuntar a la dirección base del IP de control `RegisterControl_leds` (`FSM_CONTROL_BASEADDR`).

3. **Línea 142:**
   - **Hueco original:** `Xil_Out32(FSM_CONTROL_BASEADDR + <???>, value);`
   - **Corrección:** `Xil_Out32(FSM_CONTROL_BASEADDR + FSM_VALUE_REG, value);`
   - **Justificación:** El registro donde se escribe el valor a mostrar en modo VALUE es `FSM_VALUE_REG` (offset 0x04).

4. **Línea 262:**
   - **Hueco original:** `Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, <???>);`
   - **Corrección:** `Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RESET);`
   - **Justificación:** Inicializa la secuencia de reset del canal de transmisión MM2S escribiendo el bit `DMA_CR_RESET`.

5. **Línea 263:**
   - **Hueco original:** `Xil_Out32(<???> + S2MM_DMACR, DMA_CR_RESET);`
   - **Corrección:** `Xil_Out32(DMA_S2MM_BASE + S2MM_DMACR, DMA_CR_RESET);`
   - **Justificación:** Aplica el comando de reset al canal receptor S2MM escribiendo en su registro base `DMA_S2MM_BASE`.

6. **Línea 353:**
   - **Hueco original:** `Xil_Out32(DMA_S2MM_BASE + <???>, DMA_CR_RUNSTOP);`
   - **Corrección:** `Xil_Out32(DMA_S2MM_BASE + S2MM_DMACR, DMA_CR_RUNSTOP);`
   - **Justificación:** Pone en marcha el motor de recepción S2MM activando el bit `DMA_CR_RUNSTOP` en el registro `S2MM_DMACR`.

7. **Línea 458:**
   - **Hueco original:** `fsm_set_mode(<???>);`
   - **Corrección:** `fsm_set_mode(FSM_MODE_RIGHT);`
   - **Justificación:** La opción interactiva '1' del menú CLI activa la animación hacia la derecha (`FSM_MODE_RIGHT`).

8. **Línea 524:**
   - **Hueco original:** `<???>(uart_rx_task, "uart_rx", configMINIMAL_STACK_SIZE, NULL, 3, NULL);`
   - **Corrección:** `xTaskCreate(uart_rx_task, "uart_rx", configMINIMAL_STACK_SIZE, NULL, 3, NULL);`
   - **Justificación:** En FreeRTOS, la API estándar para instanciar dinámicamente una tarea del sistema operativo es `xTaskCreate`.

---

## 3. `petalinux/app/fpga_ctl.h`

1. **Línea 17:**
   - **Hueco original:** `enum fsm_mode { FSM_IDLE = 0, FSM_RIGHT, <???>, FSM_VALUE, FSM_FIFO };`
   - **Corrección:** `enum fsm_mode { FSM_IDLE = 0, FSM_RIGHT, FSM_LEFT, FSM_VALUE, FSM_FIFO };`
   - **Justificación:** Se agrega el identificador para el modo 2 (`FSM_LEFT`) en la enumeración utilizada por la aplicación de usuario en Linux.

---

## 4. `petalinux/app/fpga_ctl.c`

1. **Línea 150** (original 125):
   - **Hueco original:** `wr(dma_tx, MM2S_DMACR, <???>);`
   - **Corrección:** `wr(dma_tx, MM2S_DMACR, CR_RESET);`
   - **Justificación:** Emite la orden de reset por software al canal MM2S mediante la macro local `CR_RESET`.

2. **Línea 156** (original 131):
   - **Hueco original:** `wr(dma_tx, <???>, 0x7000);`
   - **Corrección:** `wr(dma_tx, MM2S_DMASR, 0x7000);`
   - **Justificación:** Limpia los flags de interrupción en el registro de estado `MM2S_DMASR` del controlador DMA.

3. **Línea 159** (original 134):
   - **Hueco original:** `wr(dma_tx, MM2S_DMACR, <???>);`
   - **Corrección:** `wr(dma_tx, MM2S_DMACR, CR_RUN);`
   - **Justificación:** Habilita el procesamiento del canal MM2S activando el bit de ejecución `CR_RUN`.

4. **Línea 168** (original 143):
   - **Hueco original:** `if (dma_wait(<???>, MM2S_DMASR, "MM2S")) return -1;`
   - **Corrección:** `if (dma_wait(dma_tx, MM2S_DMASR, "MM2S")) return -1;`
   - **Justificación:** Espera la finalización de la transferencia en el canal MM2S pasando el puntero de mapeo virtual `dma_tx`.

---

## 5. `petalinux/app/main.c`

1. **Línea 88:**
   - **Hueco original:** `case 1: fsm_set_mode(<???>); break;`
   - **Corrección:** `case 1: fsm_set_mode(FSM_RIGHT); break;`
   - **Justificación:** La opción 1 del menú interactivo en consola Linux configura el periférico en modo `FSM_RIGHT`.

2. **Línea 89:**
   - **Hueco original:** `case 2: <???>(FSM_LEFT);  break;`
   - **Corrección:** `case 2: fsm_set_mode(FSM_LEFT);  break;`
   - **Justificación:** La opción 2 del menú invoca la función `fsm_set_mode` pasando como argumento `FSM_LEFT`.

---

## 6. `vivado/constraints/arty_z7_20_c.xdc`

1. **Líneas comentadas para Etapa 1:**
   - **Situación:** En el XDC original, las líneas para `sysclk`, `sw[0..1]`, `btn[0..3]` y `tick` estaban comentadas con `#`.
   - **Corrección:** Para la Etapa 1 (módulo `top_leds.vhd`) se descomentan `sysclk`, `sw[0..1]`, `btn[0..3]`, `led[0..3]` y `tick`. Para la Etapa 3 (Block Design), se comentan `sysclk`, `sw` y `btn`, manteniendo únicamente `led` y `tick` según lo exigido por el diseño de bloques.
   - **Justificación:** En la Etapa 1 la FPGA recibe el reloj de placa de 125 MHz y las entradas manuales directamente; en la Etapa 3 el reloj proviene del Zynq PS (`FCLK_CLK0`) y el control proviene de AXI-Lite.
