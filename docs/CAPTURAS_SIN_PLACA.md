# Capturas de la etapa Linux: qué se pudo ejecutar y qué no

Este documento cubre los 7 marcadores `[PENDIENTE-ESTUDIANTE]` de la parte
Linux/PetaLinux de `guia_completa.md`. No hay placa conectada
(`lsusb -d 0403:6010` vacío en host y VM) ni imagen de PetaLinux construida,
así que se separa cada entregable en tres niveles honestos:

| Nivel | Significado |
|---|---|
| **EJECUTADO** | El comando se ejecutó de verdad y la imagen es una captura real de la VM. |
| **SIMULADO** | Imagen ilustrativa del *formato* esperado. Lleva marca de agua; **no** es evidencia. |
| **REQUIERE HARDWARE** | Solo se puede obtener con la Arty Z7-20 arrancando Linux. |

Las imágenes simuladas viven en `docs/img/capturas_simuladas/` (con
`LEEME.txt`), nunca en `docs/img/capturas/`.

---

## 1. Compilación de la app (`gcc -O2 -Wall main.c fpga_ctl.c -o fsm_demo`)

**Estado: EJECUTADO (compilación cruzada en la VM).**

El rootfs de PetaLinux no trae `gcc` (hallazgo ya documentado), así que la
compilación real se hizo con el toolchain ARM que instala Vitis 2022.2:

```bash
export PATH=$HOME/Xilinx/Vitis/2022.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin:$PATH
cd ~/FPGA/petalinux/app
arm-linux-gnueabihf-gcc -O2 -Wall main.c fpga_ctl.c -o fsm_demo
```

Resultado real: **0 warnings**, binario `ELF 32-bit LSB, ARM, EABI5`,
17 868 bytes (`file` lo confirma como ARM Linux, no x86).

- Imagen real: `docs/img/capturas/compilacion_fsm_demo_cross.png`
- Cubre los dos marcadores que piden esa compilación (sección 4.2 y 6).

En la placa, con un rootfs que incluya `gcc`, el comando sería el de la guía
tal cual y la salida sería la misma (sin warnings). Ese caso concreto es
**REQUIERE HARDWARE** solo si el profesor exige que el binario se genere *en*
la placa.

## 2. hexdump con los bytes `66 55 99 aa`

**Estado: EJECUTADO (en la VM; la guía lo pide en el PC/host).**

Es un paso de preparación en el PC, no en la placa: `bit2bin.py` convierte el
`.bit` y `hexdump` lo inspecciona. Se ejecutó sobre el bitstream real del
proyecto (`hardware_wrapper.bit`, 4 045 676 B):

```bash
python3 bit2bin.py hardware_wrapper.bit mi_diseno.bin
hexdump -C -n 64 mi_diseno.bin
```

Salida real (recortada):

```text
00000000  ff ff ff ff ...
00000020  bb 00 00 00 44 00 22 11 ...
00000030  66 55 99 aa 00 00 00 20  01 20 02 30 00 00 00 00  |fU..... . .0....|
```

`66 55 99 aa` aparece en el offset `0x30`, sin cabecera legible del `.bit`.

- Imagen real: `docs/img/capturas/hexdump_mi_diseno.png`

## 3. Arranque hasta el login

**Estado: REQUIERE HARDWARE.** Imagen simulada:
`docs/img/capturas_simuladas/arranque_linux_login_SIMULADO.png`.

Necesita una imagen de PetaLinux (BOOT.BIN + image.ub + rootfs) en la microSD
y la consola serie. No se construyó PetaLinux (fuera de alcance del trabajo),
así que ni siquiera existe el `BOOT.BIN` que arrancaría.

## 4. `fpga_manager/fpga0/state` = `operating`

**Estado: REQUIERE HARDWARE.** Imagen simulada:
`docs/img/capturas_simuladas/fpga_manager_state_SIMULADO.png`.

Depende del kernel de PetaLinux y del overlay cargado; no hay kernel en la VM
que lo pueda mostrar.

## 5. `devmem` antes/después de escribir MODE

**Estado: REQUIERE HARDWARE.** Imagen simulada:
`docs/img/capturas_simuladas/devmem_mode_SIMULADO.png`.

`/dev/mem` sobre `0x43C00000` solo tiene sentido con la PL programada en la
placa. En la VM esa dirección no existe.

## 6. DMA 16/16 bajo Linux

**Estado: REQUIERE HARDWARE.** Imagen simulada:
`docs/img/capturas_simuladas/dma_16_16_linux_SIMULADO.png`.

La simulación usa la regla real del hardware (`stream_transform`: impar +5,
par −2 en 32 bits) y el formato real de `petalinux/app/main.c`, pero los
valores de `RECEIVED` son calculados, no leídos por DMA.

---

## Cómo convertirlas en evidencia real

1. Conectar la placa al **PROG UART (J14)** y comprobar en el host:
   `lsusb -d 0403:6010`.
2. Relanzar la VM con passthrough (`./vm/stop_vm.sh && ./vm/launch_vm.sh`).
3. Arrancar la imagen de PetaLinux desde la SD (jumper en SD) y abrir
   `picocom -b 115200 /dev/ttyUSB1`.
4. Ejecutar `load_overlay.sh`, `cat /sys/class/fpga_manager/fpga0/state`,
   `devmem ...` y `./fsm_demo mi_diseno.bin` (opción 4).
5. Repetir las capturas con `xfce4-screenshooter` en `docs/img/capturas/` y
   sustituir las marcas de la guía.

Mientras no exista la placa, en el informe esas figuras deben ir etiquetadas
como **simulación del formato esperado**, no como resultado.
