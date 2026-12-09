# docs/EJECUCION_VM.md — Ejecución real en la VM (Vivado + Vitis)

**Alcance:** sesión de trabajo del **09-12-2026** en la VM Ubuntu 22.04
(`pynq-vm`, host `fisica`) con **Vivado/Vitis 2022.2**. Se ejecutó el flujo
completo del laboratorio **excepto PetaLinux**, tal como se pidió. El material
de PetaLinux se conserva en `petalinux/` pero **no se ejecutó en esta sesión**.

**Target:** Digilent **Arty Z7-20** (`xc7z020clg400-1`, board
`digilentinc.com:arty-z7-20:part0:1.1`). El repositorio venía migrado de
PYNQ-Z1/Z2 a esta placa; la VM tiene instalado el board file de la Arty y no el
de la PYNQ.

**Carpeta del proyecto en la VM:** `~/FPGA` (`/home/julian/FPGA`).

## 1. Entorno comprobado

| Herramienta | Ruta / versión | Estado |
|---|---|---|
| Vivado | `~/Xilinx/Vivado/2022.2` → `vivado -version` = 2022.2 | EJECUTADO |
| Vitis / XSCT | `~/Xilinx/Vitis/2022.2` | EJECUTADO |
| Board part | `digilentinc.com:arty-z7-20:part0:1.1` | EJECUTADO (`get_board_parts`) |
| Python | `/usr/bin/python3` | EJECUTADO |
| GCC host | `/usr/bin/gcc` | EJECUTADO |
| ARM Linux GCC | `~/Xilinx/Vitis/2022.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin/arm-linux-gnueabihf-gcc` | disponible |
| GHDL / dtc | no instalados en la VM | se ejecutaron en el host Fedora |
| Placa Arty por USB | `lsusb -d 0403:6010` vacío | REQUIERE HARDWARE |

## 2. Comandos ejecutados y resultados

### 2.1 Verificación estática de la especificación (EJECUTADO)

```bash
cd ~/FPGA
python3 vivado/scripts/verify_bd.py
```

Resultado: **182/182 PASS, 0 errores, 0 advertencias**. Comprueba identidad de
placa, celdas, parámetros del PS7, interfaces, nets, direcciones
`0x43C00000 / 0x40400000 / 0x40410000` y redes de reloj/reset.

### 2.2 Empaquetado del IP AXI-Lite (EJECUTADO)

```bash
source ~/Xilinx/Vivado/2022.2/settings64.sh
vivado -mode batch -nojournal -log logs/package_ip.log \
       -source vivado/scripts/package_ip.tcl
```

Resultado: **EXIT=0**. IP `xilinx.com:user:RegisterControl_leds:1.0`
empaquetado en `vivado/ip_repo/RegisterControl_leds_1_0/` con los puertos
`mode[2:0]`, `val[3:0]`, `rgb_period[15:0]`, `rgb_color[5:0]` y `rgb_enable`.

> Hallazgo: la primera ejecución falló por corchetes Tcl en `puts`
> (`invalid command name "ETAPA"`). Corregido en `package_ip.tcl` y
> `etapa1.tcl`; ver `docs/HALLAZGOS_GUIA.md` #19.

### 2.3 Block Design, síntesis, implementación y XSA (EJECUTADO)

```bash
vivado -mode batch -nojournal -log logs/build_bd.log \
       -source vivado/scripts/build_bd.tcl
```

Resultado: **EXIT=0**.
- `validate_bd_design`: sin errores.
- Síntesis, place & route y `write_bitstream`: **0 errores**.
- Bitstream: `vivado/build_hardware/lab_fsm_hardware.runs/impl_1/hardware_wrapper.bit`
  (4 045 676 bytes).
- XSA con bitstream: `~/FPGA/hardware_wrapper.xsa` (445 254 bytes).
- Address Editor (comprobado por el propio script y en el `hardware.hwh` del
  XSA): `RegisterControl_leds_0 = 0x43C00000`, `axi_dma_reception =
  0x40400000`, `axi_dma_transmission = 0x40410000`, los tres con rango 64K.
- Timing (reporte `hardware_wrapper_timing_summary_routed.rpt`):
  **WNS +2.383 ns, TNS 0.000, WHS +0.041 ns, THS 0.000, 0 endpoints
  incumplidos** sobre 9 426 endpoints. "All user specified timing constraints
  are met."
- Utilización: 2 457 LUT (4.62 %), 3 493 FF (3.28 %), 4 BRAM, 1 DSP,
  10 IOB.
- DRC de bitstream: 0 errores, 8 warnings, 2 advisories (los warnings son de
  pipelining del DSP del control RGB y de nets sin carga dentro de IPs de
  Xilinx; no impiden generar el bitstream).

> Incidencia real y corrección: el primer build automatizado colocó
> `RegisterControl_leds` en `0x40000000` (el asignador automático de Vivado
> rellena desde `0x40000000` y el IP solo necesita 4K). Las apps y la guía
> esperan `0x43C00000`, así que el diseño habría fallado en placa. Se añadió a
> `build_bd.tcl` el forzado explícito de los tres offsets (con aborto si no
> coinciden) y 3 comprobaciones nuevas a `verify_bd.py` (182/182). Los valores
> de esta sección son del build corregido; ver `docs/HALLAZGOS_GUIA.md` #20.

### 2.4 Etapa 1 — RTL puro `top_leds` (EJECUTADO)

```bash
vivado -mode batch -nojournal -log logs/etapa1.log \
       -source vivado/scripts/etapa1.tcl
```

Resultado: **EXIT=0**. `check_syntax -fileset sources_1` sin errores,
síntesis + implementación + bitstream correctos:
- `vivado/build_etapa1/top_leds.bit` (4 045 668 bytes).
- Timing: **WNS +3.775 ns, TNS 0.000, WHS +0.240 ns, THS 0.000,
  0 endpoints incumplidos** (58 endpoints).
- Utilización: 14 LUT, 32 FF, 12 IOB.
- DRC: 0 errores; 1 warning `ZPS7-1` (esperado en un diseño puramente PL sin
  PS7).

> La primera ejecución falló porque el script usaba `check_syntax -filesets`
> (plural). En Vivado 2022.2 la opción correcta es `-fileset` (singular).
> Corregido y reejecutado; ver `docs/HALLAZGOS_GUIA.md` #3.

### 2.5 Plataforma de Vitis (EJECUTADO)

```bash
source ~/Xilinx/Vitis/2022.2/settings64.sh
env -u DISPLAY xsct vitis/scripts/create_platform.tcl
```

Resultado: **EXIT=0**. Plataforma `hardware_platform` creada desde el XSA y
compilada:
- Dominios: `standalone_domain` y `freertos_domain` sobre `ps7_cortexa9_0`.
- `FreeRTOSConfig.h`: `configTICK_RATE_HZ = 1000` y
  `configTOTAL_HEAP_SIZE = 65536` bytes (64 KB), como pide la guía.
- FSBL: `vitis/workspace/hardware_platform/zynq_fsbl/fsbl.elf` (452 364 bytes).
- Plataforma exportada: `vitis/workspace/hardware_platform/export/hardware_platform/hardware_platform.xpfm`.
- `xparameters.h` del BSP confirma `XPAR_REGISTERCONTROL_LEDS_0_BASEADDR =
  0x43C00000` (y `XPAR_AXI_DMA_RECEPTION_BASEADDR = 0x40400000`,
  `XPAR_AXI_DMA_TRANSMISSION_BASEADDR = 0x40410000`): el software y el
  hardware usan el mismo mapa de direcciones.

### 2.6 Aplicaciones bare-metal y FreeRTOS (EJECUTADO)

```bash
env -u DISPLAY xsct vitis/scripts/build_apps.tcl
```

Resultado: **EXIT=0**. Las dos aplicaciones compilan contra la plataforma
creada desde el XSA:
- `vitis/workspace/main_baremetal/Debug/main_baremetal.elf` — 250 240 bytes;
  `text 29 857 + data 1 144 + bss 22 704 = 53 705`.
- `vitis/workspace/main_freertos/Debug/main_freertos.elf` — 503 488 bytes;
  `text 91 028 + data 3 340 + bss 88 880 = 183 248`.
- Sin errores de compilación ni warnings del código de usuario (los únicos
  mensajes son `sysconfig command is DEPRECATED` de la herramienta Vitis).
- `main_freertos.c` usa `xQueueCreate(128, sizeof(uint8_t))` con
  `xQueueSend`/`xQueueReceive`; el comentario de cabecera que decía
  "StreamBuffer" se corrigió a "xQueue".
- `build_apps.tcl` se hizo reejecutable: elimina las apps previas
  (`app remove`) antes de crearlas. Se reejecutó sobre el código final y volvió
  a terminar con **EXIT=0**.

## 3. Verificación en el host (sin herramientas AMD)

| Prueba | Comando | Resultado |
|---|---|---|
| Testbenches GHDL (6) | `ghdl -a/-e/-r --std=08` con `vivado/src/*.vhd`, `vivado/ip_repo/.../hdl/*.vhd` y `vivado/tb/*.vhd` | **6/6 SUCCESS** |
| Verificador de la spec | `python3 vivado/scripts/verify_bd.py` | **182/182 PASS** (también en la VM) |
| Sintaxis C bare-metal/FreeRTOS | `gcc -fsyntax-only -Wall -Wextra -I vitis/tests/stubs ...` | **0 warnings** |
| Algoritmo x+5 / x−2 y 16/16 | `vitis/tests/test_algo.c` (compilado y ejecutado en la VM) | **PASS**, incluido 0→4294967294 |

## 4. Artefactos que quedan en `~/FPGA`

- `hardware_wrapper.xsa` — plataforma de hardware con bitstream.
- `vivado/build_hardware/.../hardware_wrapper.bit` — bitstream.
- `vivado/build_etapa1/top_leds.bit` — bitstream de la etapa 1.
- `vitis/workspace/hardware_platform/` — plataforma y BSPs.
- `vitis/workspace/main_baremetal/Debug/main_baremetal.elf`.
- `vitis/workspace/main_freertos/Debug/main_freertos.elf`.
- `logs/` — salidas completas de Vivado y XSCT.

## 5. Lo que NO se ejecutó

- **PetaLinux**: fuera de alcance por indicación del estudiante. Los scripts y
  overlays siguen en `petalinux/`.
- **Placa real**: no hay cable USB de la Arty conectado al host en esta sesión
  (`lsusb -d 0403:6010` vacío). Programar el bitstream, abrir la UART y correr
  las apps en la placa queda como **REQUIERE HARDWARE**.

## 6. Reproducción en un solo comando

```bash
cd ~/FPGA
./build_vivado_vitis.sh
```

Opciones: `--skip-etapa1`, `--only-hw`, `--only-vitis`.
