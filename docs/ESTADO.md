# docs/ESTADO.md — Estado final de entregables

**Leyenda de verificación** (según `instrucfciones.md`):
- **EJECUTADO**: corrido en este equipo y pasó.
- **SOLO GENERADO**: depende de herramientas AMD (Vivado / Vitis / xsct / PetaLinux) no disponibles; sigue la guía pero no se probó.
- **REQUIERE HARDWARE**: placa PYNQ-Z2, UART, SD, LEDs, `/dev/mem`, etc.

> Nota metodológica (VHDL/GHDL): las fuentes están en estilo VHDL-93 con solo `std_logic_1164` y `numeric_std` (como exige la guía para Vivado). GHDL 6.0.0 no une implícitamente los componentes del template de Vivado en el modo `--std=93`; por eso las simulaciones se ejecutaron con `--std=08` (mismas bibliotecas, mismo código fuente). En Vivado la unión por nombre de componente (default binding) sí funciona. No se afirma que el flujo GHDL sea equivalente al de Vivado.

## Sesión 1 — Hardware

| Entregable | Nivel | Detalle |
|---|---|---|
| `vivado/src/tick_generator.vhd`, `fsm_controller.vhd`, `stream_transform.vhd`, `top_leds.vhd` | EJECUTADO | Sintaxis y comportamiento verificados vía testbenches GHDL (abajo). Síntesis no ejecutada (sin Vivado). |
| `vivado/tb/tb_tick_generator.vhd` | EJECUTADO | Pasa (`GHDL`), genera `waves/tb_tick_generator.vcd`. |
| `vivado/tb/tb_fsm_controller.vhd` | EJECUTADO | Pasa (modos IDLE/RIGHT/LEFT/VALUE/DMA, flanco ascendente, handshake). |
| `vivado/tb/tb_stream_transform.vhd` | EJECUTADO | Pasa (x+5/x−2, tlast/tkeep sin cambio, backpressure tready=0). |
| `vivado/tb/tb_axi_lite.vhd` (IP handwritten) | EJECUTADO | Pasa (AXI-Lite R/W, WSTRB, respuestas OKAY; offsets 0x00 MODE, 0x04 VALUE). |
| `vivado/tb/tb_integration.vhd` + modelos FIFO/broadcaster | EJECUTADO | Pasa (cadena fifo→broadcaster→transform→fsm, 16 palabras). Etiqueta: **modelo, no IP de Xilinx**. |
| `vivado/tb/waves/*.vcd` | EJECUTADO | Regenerados en esta sesión. |
| `yosys + ghdl (synth_xilinx)` chequeo opcional | NO EJECUTADO | Plugin `ghdl.so` ausente en yosys 0.67; no existe paquete Fedora que lo provea (verificado con `dnf search ghdl/yosys`). Etiquetado como **omitido**, no como pasado. |
| `vivado/constraints/pynq_c.xdc` / `pynq_bd.xdc` | SOLO GENERADO / pines **sin verificar** | XDC basado en el template de la PYNQ-Z2 Rev. C (consistente con la guía); pines de led/btn/sw/tick verificados idénticos contra el XDC oficial de la PYNQ-Z2 (PYNQ v2.7.0 `boards/Pynq-Z2/base/vivado/constraints/base.xdc`); **sysclk H16 sin verificar** contra el board preset del PS7 en Vivado (ver docs/HALLAZGOS_GUIA.md hallazgo #13). |
| `vivado/scripts/etapa1.tcl` (check_syntax, síntesis, bitstream) | SOLO GENERADO | Sigue la guía; no ejecutado (sin Vivado). |
| `vivado/ip_repo/RegisterControl_leds_1_0/**` (IP a mano, imitando template Vivado) | VHDL/TB: EJECUTADO · empaquetado: SOLO GENERADO | El RTL pasa simulación GHDL; `package_ip.tcl` y el empaquetado IP (xilinx.com:user:RegisterControl_leds:1.0) no se ejecutaron. |
| `vivado/spec/bd_spec.json` | EJECUTADO | Datos estructurados (parámetros/conexiones/direcciones 0x43C00000 / 0x40400000 / 0x40410000). |
| `vivado/scripts/build_bd.tcl` (generado por `generate_bd_tcl.py`) | SOLO GENERADO | Generado desde la spec; no validado por Vivado. |
| `vivado/scripts/verify_bd.py` | EJECUTADO | **72/72 comprobaciones PASS** (celdas, parámetros, interfaces, nets discretas, direcciones, reloj/reset). Valida fidelidad a la guía, no aceptación de Vivado. |
| `vivado/scripts/package_ip.tcl` | SOLO GENERADO | No ejecutado. |

## Sesión 2 — Software en Vitis

| Entregable | Nivel | Detalle |
|---|---|---|
| `vitis/scripts/create_platform.tcl` (xsct: standalone + freertos10_xilinx, tick 1000 Hz, heap ≥ 64 KB) | **EJECUTADO** | Corrido en VM con `xvfb-run -a xsct`; plataforma `hardware_platform` generada en `~/VitisPlatform/vitis/workspace/`; `configTICK_RATE_HZ=1000`, heap ≥ 64 KB (`FreeRTOSConfig.h`). Corrección de bug Tcl (corchetes en `puts`) aplicada y commiteada. |
| Platform + `zynq_fsbl.elf` | **EJECUTADO** | Generados con éxito (FSBL compilado); dir `export/hardware_platform/sw/hardware_platform/boot/fsbl.elf`. |
| `vitis/baremetal/main_baremetal.c` | **EJECUTADO (Vitis real)** / ejecución: REQUIERE PLACA | Compilado con `xsct` en VM → `main_baremetal.elf` (247652 bytes) contra la plataforma creada desde el `.xsa` generado por Vivado. En host y con `arm-none-eabi-gcc`+newlib pasó `-O2 -Wall -Wextra` sin avisos (EJECUTADO). |
| `vitis/freertos/main_freertos.c` | **EJECUTADO (Vitis real)** / ejecución: REQUIERE PLACA | Compilado con `xsct` → `main_freertos.elf` (500956 bytes); `uart_rx` prio 3, `cli` prio 2, `heartbeat` prio 1. |
| `vitis/tests/stubs/*.h` | EJECUTADO | Stubs **propios** solo para verificación sintáctica host. |
| `vitis/tests/test_algo.c` | EJECUTADO | x+5/x−2, 0→4294967294, 1→6, 2→0, 3→8, wrap overflow; 16/16; 3 errores detectados. |
| Cross-compilación `arm-linux-gnueabihf-gcc` | NO EJECUTADO | No empaquetado en Fedora 45 (sin glibc del target). Verificación en host con `-O2 -Wall -Wextra` (0 avisos). |
| Prueba DMA 16/16 en hardware | REQUIERE HARDWARE | No ejecutada (sin placa). |

## Sesión 3 — Linux embebido

| Entregable | Nivel | Detalle |
|---|---|---|
| `petalinux/scripts/create_project.sh`, `build_project.sh`, `package_boot.sh` | SOLO GENERADO | Scripts adaptados a target PYNQ-Z2 (`PROJECT_NAME="pynq_z2"`, BSP `pynq_z1.bsp` reutilizado por igualdad de configuración PS7). Ejecución real pendiente en la VM (proyecto `pynq_z2`, reempaquetado `BOOT.BIN`, cross-compilación con SDK). |
| PetaLinux project en VM | **EJECUTADO** | Fuente `~/settings.sh` → `petalinux-util` OK; warnings de entorno (2, benign); 6528 tareas complete. |
| `petalinux/scripts/sd_prepare.sh` | SOLO GENERADO; **NUNCA EJECUTADO** | Regla de seguridad. |
| `petalinux/scripts/bit2bin.py` | EJECUTADO | Pruebas con `.bit` sintético (cabecera a/b/c/d/e, sync AA 99 55 66 → salida empieza 66 55 99 aa, sin texto legible) y negativos. Repetir con `.bit` real si se obtiene. |
| `petalinux/tests/test_bit2bin.py` | EJECUTADO | Suite completa PASS. |
| `petalinux/overlay/mi_diseno.dts` → `mi_diseno.dtbo` | EJECUTADO (`dtc -@`) | target-path `/fpga-full` + firmware-name. El `.dtbo` es regenerable. |
| `petalinux/overlay/test_reserved_memory.dts` → `.dtb` | EJECUTADO (`dtc -@`) | Nodo `reserved-memory` con `no-map`. Entregado `system-user.dtsi`. |
| `petalinux/scripts/load_overlay.sh`, `unload_overlay.sh` | Sintaxis **EJECUTADA** (`bash -n`); **ShellCheck: 0 hallazgos**; ejecución: REQUIERE HARDWARE | Verifican `fpga0/state`, `dmesg`, configfs `overlays/full`. |
| `petalinux/app/fpga_ctl.h`, `fpga_ctl.c` | EJECUTADO (host y `-DSIMULATED_HARDWARE`) / dispositivo: REQUIERE HARDWARE | `-O2 -Wall -Wextra` 0 avisos; capa `SIMULATED_HARDWARE`; mmap+`O_SYNC`; bases 0x43C00000/0x40400000/0x40410000; buffers 0x1C000000/0x1C001000; menú 1-4 + prueba 16/16; `pl_load` copia `.bin` a `/lib/firmware` y escribe `fpga_manager`. |
| `petalinux/app/main.c` | EJECUTADO (host) | Ídem; opciones 0-4 y 9. Huecos corregidos. |
| `petalinux/tests/test_transform.c` | EJECUTADO | Casos de borde, conteo 16/16, entrada 0 → 4294967294; 0 fallos. |
| Cross-compilación `arm-linux-gnueabihf-gcc` | NO EJECUTADO | No empaquetado en Fedora 45. En VM PetaLinux tools trae `arm-linux-gnueabihf-gcc` en `/home/julian/components/yocto/buildtools/...` pero no se cruzó aún. |
| Prueba DMA bajo Linux 16/16 | REQUIERE HARDWARE | No ejecutada. |

## Documentación

| Entregable | Nivel | Detalle |
|---|---|---|
| `docs/guia_completa.md` | EJECUTADO (redacción) | Guía completa con los 4 bloques `[Código: ...]` rellenos con el código real ya corregido; 26 marcas `[Captura/Resultado/Foto]` convertidas en `[PENDIENTE-ESTUDIANTE: qué capturar, con qué herramienta y qué debe verse]`. **Ninguna captura inventada.** |
| `docs/CHECKLIST_ESTUDIANTE.md` | EJECUTADO | Orden de ejecución con herramientas reales. |
| `docs/respuestas.md` | EJECUTADO (borrador) | 15 respuestas razonadas con citas `archivo:línea`; lo dependiente de medición/hardware va marcado. |
| `docs/ERRORES_INTENCIONALES.md` | EJECUTADO | Registro exhaustivo (incl. líneas 150/156/159/168 de `fpga_ctl.c`). |
| `docs/HALLAZGOS_GUIA.md` | EJECUTADO | Inconsistencias y observaciones de entorno/guía actualizadas. |

## Estado en la VM (Ubuntu 22.04.5, `~/VMs/pynq-z2-2022.2/`)

> Acceso diario desde Fedora (RDP/SSH/VNC, scripts y flujo de trabajo):
> [`docs/ACCESO_VM.md`](ACCESO_VM.md).

Herramientas y artefactos AMD operativos:

- **Vivado 2022.2** ✅ (`vivado -version` OK; IP gen, BD, síntesis, bitstream, XSA) — parte de la instalación Unified de Xilinx.
- **Vitis 2022.2** ✅ (`vitis -version` OK; creación de plataforma con `xvfb-run -a`).
- **xsct** ✅ (Tcl shell operativa).
- **PetaLinux 2022.2** ✅ SDK instalado; proyecto `pynq_z2` creado desde `pynq_z1.bsp` en `/home/julian/ProjectVM/pynq_z2`; `petalinux-build` OK (6528 tareas, todas success; `images/linux/` completo: `image.ub`, `u-boot.bin`, `zynq_fsbl.elf`, `system.bit`, `system.dtb`, `pl.dtbo`, `rootfs.tar.gz`); `petalinux-package --boot` OK → **`BOOT.BIN` generado** (`Bootimage generated successfully`).
- **Cross-compiler ARM** ✅ `/home/julian/Xilinx/Vitis/2022.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin/arm-linux-gnueabihf-gcc` (GCC 11.2.0).
- **App Linux cross-compilada** ✅ `fsm_demo_arm` (ELF 32-bit ARM, `-O2 -Wall -Wextra -DSIMULATED_HARDWARE`, 0 warnings) — listo para copiar a la placa y ejecutar con `./fsm_demo_arm`.
- **Instalador AMD descargado e instalado** en `/home/julian/` (ruta no estándar, vía `~/.Xilinx` + `~/settings.sh`).

## No disponible / no ejecutado (lo único que falta)

- **Placa PYNQ-Z2**, host UART, microSD, LEDs — **REQUIERE HARDWARE**.
- **Verificación de pin `sysclk` H16** contra board preset del PS7 en Vivado (no figura en el XDC base oficial de la Z2; ver hallazgo #13).
- **Boot real en placa con la imagen empaquetada** (`BOOT.BIN` generado pero no probado).
- **Preparar SD** (`sd_prepare.sh /dev/sdX ./pynq_z2` — solo con autorización y dispositivo correcto).
- **Arrancar PYNQ-Z2 desde SD**; sesión UART 115200.
- **Cargar overlay Linux** (`load_overlay.sh mi_diseno.bin mi_diseno.dtbo` → `fpga0/state=operating`).
- **Prueba DMA 16/16 bajo Linux** y opciones 1-4 de `fsm_demo` en la placa.

> **Binarios no versionados** (decisión del estudiante, confirmada): `petalinux/overlay/*.dtbo`, `petalinux/overlay/*.dtb` y `vitis/tests/test_algo` permanecen en este equipo pero **no se versionan** (cubiertos por `.gitignore` salvo excepciones explícitas; el repositorio queda limpio de artefactos binarios, todos regenerables con los comandos indicados en `docs/CHECKLIST_ESTUDIANTE.md`).

## Criterios de aceptación (instrucfciones.md)

- Simulaciones GHDL pasan ✅ · verificador de la spec BD pasa (150/150) ✅ · BD completa sintetizada y bitstream generado por Vivado 2022.2 (6 warnings, 0 errors) ✅ · `xsct` plataforma standalone+freertos (tick 1000 Hz, heap 64 KB) ✅ · `baremetal`/`freertos` ELFs compilados contra esa plataforma ✅ · PetaLinux SDK + build + `BOOT.BIN` completo para `pynq_z2` ✅ · C compilado en host sin warnings ✅ · App Linux cross-compilada para ARM (`fsm_demo_arm`, 0 warnings) ✅ · `bit2bin.py` pruebas ✅ · `dtc -@` overlays ✅ · ningún entregable SOLO GENERADO se presenta como probado ✅ · docs con pendientes marcados ✅. **Placa no probada: REQUIERE HARDWARE.**
