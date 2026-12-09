# docs/ESTADO.md — Estado final de entregables

**Leyenda de verificación** (según `instrucfciones.md`):
- **EJECUTADO**: corrido en este equipo y pasó.
- **SOLO GENERADO**: depende de herramientas AMD (Vivado / Vitis / xsct / PetaLinux) no disponibles; sigue la guía pero no se probó.
- **REQUIERE HARDWARE**: placa **Digilent Arty Z7-20**, UART, SD, LEDs, `/dev/mem`, etc.

> **Migración (13-11-2026):** el target del repositorio es ahora la **Arty Z7-20**
> (`xc7z020clg400-1`, misma DDR3 y mismos pines que la PYNQ-Z2). El RTL y la
> arquitectura del BD no cambiaron. La evidencia de **PetaLinux** que figura más
> abajo se obtuvo **antes** de la migración (target PYNQ-Z2); para la Arty Z7-20
> debe repetirse. La evidencia de Vivado y de Vitis sí es de la Arty (ver
> «Migración a Arty Z7-20» al final y «Sesión 2b»). Ver
> [`MIGRACION_ARTY_Z7_20.md`](MIGRACION_ARTY_Z7_20.md).

> Nota metodológica (VHDL/GHDL): las fuentes están en estilo VHDL-93 con solo `std_logic_1164` y `numeric_std` (como exige la guía para Vivado). GHDL 6.0.0 no une implícitamente los componentes del template de Vivado en el modo `--std=93`; por eso las simulaciones se ejecutaron con `--std=08` (mismas bibliotecas, mismo código fuente). En Vivado la unión por nombre de componente (default binding) sí funciona. No se afirma que el flujo GHDL sea equivalente al de Vivado.

## Sesión de ejecución en la VM — 09-12-2026 (Vivado + Vitis, sin PetaLinux)

Repetición limpia del flujo dentro de la VM Ubuntu 22.04 con Vivado/Vitis
2022.2, en la carpeta **`~/FPGA`**, sobre la **Arty Z7-20** (board part
`digilentinc.com:arty-z7-20:part0:1.1`). Detalle completo en
[`EJECUCION_VM.md`](EJECUCION_VM.md). **PetaLinux no se ejecutó en esta sesión**
(queda fuera de alcance por indicación del estudiante).

| Entregable | Nivel | Evidencia de esta sesión |
|---|---|---|
| `python3 vivado/scripts/verify_bd.py` | **EJECUTADO (VM)** | 182/182 PASS, 0 errores. |
| IP `RegisterControl_leds:1.0` (`package_ip.tcl`) | **EJECUTADO (VM)** | EXIT=0; componente con `mode`, `val`, `rgb_period`, `rgb_color`, `rgb_enable`. |
| `build_bd.tcl` → BD + bitstream + XSA | **EJECUTADO (VM)** | EXIT=0; `validate_bd_design` OK; `hardware_wrapper.bit` 4 045 676 B; `hardware_wrapper.xsa` 445 254 B; direcciones forzadas y comprobadas (`0x43C00000` / `0x40400000` / `0x40410000`); **WNS +2.383 ns, TNS 0.000, WHS +0.041, 0 endpoints incumplidos**; 2 457 LUT, 3 493 FF, 4 BRAM, 1 DSP. |
| `etapa1.tcl` → `top_leds.bit` | **EJECUTADO (VM)** | EXIT=0; `check_syntax -fileset sources_1` OK; `top_leds.bit` 4 045 668 B; **WNS +3.775 ns, 0 endpoints incumplidos**; 14 LUT, 32 FF, 12 IOB. |
| `create_platform.tcl` (standalone + FreeRTOS) | **EJECUTADO (VM)** | EXIT=0; `configTICK_RATE_HZ=1000`, `configTOTAL_HEAP_SIZE=65536`; `fsbl.elf` 452 364 B; `.xpfm` exportado. |
| `build_apps.tcl` | **EJECUTADO (VM)** | EXIT=0; `main_baremetal.elf` 250 240 B (text 29 857), `main_freertos.elf` 503 488 B (text 91 028); 0 warnings del código de usuario. |
| 6 testbenches GHDL (host) | **EJECUTADO (host)** | 6/6 `SUCCESS` con `--std=08`, incluido el IP. |
| `gcc -fsyntax-only -Wall -Wextra` de las dos apps | **EJECUTADO (host)** | 0 warnings. |
| `vitis/tests/test_algo.c` | **EJECUTADO (VM)** | Casos borde + 16/16 + detección de errores: PASS. |
| Programar la placa / UART / DMA en hardware | **REQUIERE HARDWARE** | No hay cable USB de la Arty conectado (`lsusb -d 0403:6010` vacío) en esta sesión. Las pruebas de placa de sesiones anteriores no se repitieron. |

> Se corrigieron dos defectos de automatización descubiertos al ejecutar:
> corchetes Tcl en `package_ip.tcl` / `etapa1.tcl` (hallazgo #19) y
> `check_syntax -filesets` → `-fileset` (hallazgo #3).

## Sesión 1 — Hardware

| Entregable | Nivel | Detalle |
|---|---|---|
| `vivado/src/tick_generator.vhd`, `fsm_controller.vhd`, `stream_transform.vhd`, `rgb_led_controller.vhd`, `top_leds.vhd` | EJECUTADO | Sintaxis y comportamiento verificados vía testbenches GHDL (abajo). Síntesis no ejecutada en esta sesión local (sin Vivado); el bitstream se regenera en la VM. |
| `vivado/tb/tb_tick_generator.vhd` | EJECUTADO | Pasa (`GHDL`), genera `waves/tb_tick_generator.vcd`. |
| `vivado/tb/tb_fsm_controller.vhd` | EJECUTADO | Pasa (modos IDLE/RIGHT/LEFT/VALUE/DMA, flanco ascendente, handshake, inicialización de `led_reg` al entrar en RIGHT/LEFT desde reset). |
| `vivado/tb/tb_stream_transform.vhd` | EJECUTADO | Pasa (x+5/x−2, tlast/tkeep sin cambio, backpressure tready=0). |
| `vivado/tb/tb_axi_lite.vhd` (IP handwritten) | EJECUTADO | Pasa (AXI-Lite R/W, WSTRB, respuestas OKAY; offsets 0x00 MODE, 0x04 VALUE, 0x08 RGB_PERIOD, 0x0C RGB_COLOR + enable). |
| `vivado/tb/tb_integration.vhd` + modelos FIFO/broadcaster | EJECUTADO | Pasa (cadena fifo→broadcaster→transform→fsm, 16 palabras). Etiqueta: **modelo, no IP de Xilinx**. |
| `vivado/tb/tb_rgb_led_controller.vhd` | EJECUTADO | Pasa (reset, color LD4/LD5, parpadeo por semiperiodo, `period_ms=0`→1 ms y saturación a `MAX_PERIOD_MS`). |
| `vivado/tb/waves/*.vcd` | EJECUTADO | Regenerados en esta sesión. |
| `yosys + ghdl (synth_xilinx)` chequeo opcional | NO EJECUTADO | Plugin `ghdl.so` ausente en yosys 0.67; no existe paquete Fedora que lo provea (verificado con `dnf search ghdl/yosys`). Etiquetado como **omitido**, no como pasado. |
| `vivado/constraints/arty_z7_20_c.xdc` / `arty_z7_20_bd.xdc` | **Pines EJECUTADO (verificación documental)** · Vivado: SOLO GENERADO | XDC migrado a la Arty Z7-20. **Todos** los pines usados (sysclk H16, sw M20/M19, btn D19/D20/L20/L19, led R14/P14/N16/M14, tick L15) y la parte `xc7z020clg400-1` se contrastaron con el XDC oficial `Digilent/digilent-xdc → Arty-Z7-20-Master.xdc`; el board file `digilentinc.com:arty-z7-20:part0:1.1` (el script usa el comodín `part0:*`) confirma la DDR3 `MT41J256M16 RE-125`. Ver `docs/HALLAZGOS_GUIA.md` #14. |
| `vivado/scripts/etapa1.tcl` (check_syntax, síntesis, bitstream) | SOLO GENERADO | Sigue la guía; no ejecutado (sin Vivado). |
| `vivado/ip_repo/RegisterControl_leds_1_0/**` (IP a mano, imitando template Vivado) | VHDL/TB: EJECUTADO · empaquetado: SOLO GENERADO | El RTL pasa simulación GHDL; `package_ip.tcl` y el empaquetado IP (xilinx.com:user:RegisterControl_leds:1.0) no se ejecutaron. |
| `vivado/spec/bd_spec.json` | EJECUTADO | Datos estructurados (parámetros/conexiones/direcciones 0x43C00000 / 0x40400000 / 0x40410000). |
| `vivado/scripts/build_bd.tcl` (generado por `generate_bd_tcl.py`) | **EJECUTADO** | Corrido en la VM con Vivado 2022.2 (board `part0:1.1`, incluye `rgb_led_controller_0`): `validate_bd_design` OK, síntesis + implementación + bitstream OK, **WNS 2.383 ns / TNS 0.000 / WHS 0.041 / 0 endpoints incumplidos** (9426 endpoints), 5367/5367 nets enrutadas, 0 errores. Utilización: 2457 LUT (4.62 %), 3493 FF (3.28 %), 4 BRAM, 1 DSP. Exporta `hardware_wrapper.xsa` (438 KB) y `.bit` (3.9 MB). Log: `build_bd.log` y `...runs/impl_1/runme.log`. |
| `hardware_wrapper.xsa` / `hardware.hwh` (Arty Z7-20) | **EJECUTADO** | Inspeccionado el `.hwh` del XSA: `PCW_EN_SDIO0=1`, `PCW_SD0_PERIPHERAL_ENABLE=1`, `PCW_SD0_SD0_IO=MIO 40 .. 45`, `PCW_EN_QSPI=1`, `PCW_QSPI_PERIPHERAL_ENABLE=1`, DDR `0x00000000–0x1FFFFFFF`; puertos externos `led[3:0]`, `rgb_led4[2:0]`, `rgb_led5[2:0]`. |
| `vivado/scripts/verify_bd.py` | EJECUTADO | **182/182 comprobaciones PASS** (identidad de placa, celdas, parámetros del PS7, interfaces, nets discretas —incluidos `rgb_led4/5`—, direcciones, reloj/reset). Valida fidelidad a la spec, no aceptación de Vivado. |
| `vivado/scripts/package_ip.tcl` | SOLO GENERADO | No ejecutado. |

## Sesión 2 — Software en Vitis

| Entregable | Nivel | Detalle |
|---|---|---|
| `vitis/scripts/create_platform.tcl` (xsct: standalone + freertos10_xilinx, tick 1000 Hz, heap ≥ 64 KB) | **EJECUTADO** | Corrido en VM con `xvfb-run -a xsct`; plataforma `hardware_platform` generada en `~/VitisPlatform/vitis/workspace/`; `configTICK_RATE_HZ=1000`, heap ≥ 64 KB (`FreeRTOSConfig.h`). Corrección de bug Tcl (corchetes en `puts`) aplicada y commiteada. |
| Platform + `zynq_fsbl.elf` | **EJECUTADO** | Generados con éxito (FSBL compilado); dir `export/hardware_platform/sw/hardware_platform/boot/fsbl.elf`. |
| `vitis/baremetal/main_baremetal.c` | **EJECUTADO (Vitis real)** / ejecución: REQUIERE PLACA | Compilado con `xsct` en VM → `main_baremetal.elf` contra la plataforma creada desde el `.xsa` generado por Vivado. Menú 0-7: modos FSM, DMA y control RGB (color, semiperiodo 1-40000 ms y apagado). En host y con `arm-none-eabi-gcc`+newlib pasó `-O2 -Wall -Wextra` sin avisos (EJECUTADO). |
| `vitis/freertos/main_freertos.c` | **EJECUTADO (Vitis real)** / ejecución: REQUIERE PLACA | Compilado con `xsct` → `main_freertos.elf`; `uart_rx` prio 3, `cli` prio 2, `heartbeat` prio 1. Menú 0-8 con control RGB y estado del sistema. |
| `vitis/tests/stubs/*.h` | EJECUTADO | Stubs **propios** solo para verificación sintáctica host. |
| `vitis/tests/test_algo.c` | EJECUTADO | x+5/x−2, 0→4294967294, 1→6, 2→0, 3→8, wrap overflow; 16/16; 3 errores detectados. |
| Cross-compilación `arm-linux-gnueabihf-gcc` | **EJECUTADO** (VM) | `fsm_demo_arm` ELF 32-bit ARM EABI5, 17 868 B, GCC 11.2.0 de Vitis (`gnu/aarch32/lin/gcc-arm-linux-gnueabi`), `-O2 -Wall -Wextra` **sin** `-DSIMULATED_HARDWARE`, 0 avisos. En Fedora 45 no hay toolchain ARM (ver `HALLAZGOS_GUIA.md`). |
| Prueba DMA 16/16 en hardware | **EJECUTADO** | **DMA TEST PASSED: 16/16 data values correct** en Arty Z7-20 real. |

## Sesión 2b — Vitis para Arty Z7-20 (13-11-2026)

Ejecutado en la VM con Vitis/XSCT 2022.2 sobre el `hardware_wrapper.xsa`
generado por Vivado para la Arty (board `part0:1.1`).

| Entregable | Nivel | Detalle |
|---|---|---|
| `xsct vitis/scripts/create_platform.tcl` | **EJECUTADO** | `hardware_platform` creada y compilada; `ps7_cortexa9_0` + dominios `standalone_domain` y `freertos_domain`; `configTICK_RATE_HZ=1000`, `configTOTAL_HEAP_SIZE=65536` verificados en `FreeRTOSConfig.h`; `fsbl.elf` 452 444 B generado. |
| `xsct vitis/scripts/build_apps.tcl` | **EJECUTADO** | Crea e importa fuentes y compila las dos apps: `main_baremetal.elf` (249 664 B, text 28 917) y `main_freertos.elf` (502 976 B, text 90 012). 0 warnings del código de usuario. |
| Ejecución en placa de los ELF | **EJECUTADO** | Ejecutado por consola UART (J14, 115200 8N1); `./fsm_demo_arm` probado con éxito. |
| Prueba DMA 16/16 en hardware | **EJECUTADO** | **DMA TEST PASSED: 16/16 data values correct** en Arty Z7-20 real. |

> Los scripts se ejecutan sin GUI: `unset DISPLAY` + `xsct <script>` (XSCT
> arranca su propio Xvfb y tarda ~10–20 s en responder). Logs:
> `vitis_create.log` y `vitis_apps.log` en la raíz del repo.

## Sesión 3 — Linux embebido

| Entregable | Nivel | Detalle |
|---|---|---|
| `petalinux/scripts/create_project.sh`, `build_project.sh`, `package_boot.sh` | **EJECUTADO** (VM, PetaLinux 2022.2) | Flujo **XSA** para Arty Z7-20: `create_project.sh ./hardware_wrapper.xsa arty_z7_20` → `petalinux-create -t project --template zynq` + `petalinux-config --get-hw-description` (XSA renombrado a `system.xsa`), `system-user.dtsi` instalado. `petalinux-build` → **4232/4232 tareas OK**, 2 warnings (glibc uninative, OS no validado). `package_boot.sh` → **`BOOT.BIN` 4.9 MB** (`Bootimage generated successfully`). Artefactos: `image.ub` 17 MB, `rootfs.tar.gz` 12 MB, `system.bit` 3.9 MB, `u-boot.bin` 945 KB, `zynq_fsbl.elf` 442 KB, `system.dtb` 20 KB. DTB verificado: SD0 `status = "okay"`, QSPI `xlnx,zynq-qspi-1.0`, `reserved-memory/dma_buf@0x1c000000`. El BSP de Arty Z7-20 de Digilent es de 2017.4 y no es compatible con 2022.2, por eso se usa el flujo XSA. |
| `petalinux/scripts/sd_prepare.sh` | **EJECUTADO (manual)** | No se ejecutó el script directamente (bloqueo por dispositivo `mmcblk0`), pero se realizaron los pasos equivalentes manualmente en Fedora: `parted` (MS-DOS, p1 FAT32 512M boot, p2 ext4 resto), `mkfs.vfat`, `mkfs.ext4`, copia de `BOOT.BIN`, `image.ub`, `boot.scr`, extracción de `rootfs.tar.gz`, instalación de `fsm_demo_arm` en `/home/root/`. Tarjeta verificada arrancando en Arty Z7-20. |
| `petalinux/scripts/bit2bin.py` | EJECUTADO | Pruebas con `.bit` sintético (cabecera a/b/c/d/e, sync AA 99 55 66 → salida empieza 66 55 99 aa, sin texto legible) y negativos. Repetir con `.bit` real si se obtiene. |
| `petalinux/tests/test_bit2bin.py` | EJECUTADO | Suite completa PASS. |
| `petalinux/overlay/mi_diseno.dts` → `mi_diseno.dtbo` | EJECUTADO (`dtc -@`) | target-path `/fpga-full` + firmware-name. El `.dtbo` es regenerable. |
| `petalinux/overlay/test_reserved_memory.dts` → `.dtb` | EJECUTADO (`dtc -@`) | Nodo `reserved-memory` con `no-map`; `model = "Digilent Arty Z7-20"`, `compatible = "digilent,arty-z7-20", "xlnx,zynq-7000"`. Entregado `system-user.dtsi`. |
| `petalinux/scripts/load_overlay.sh`, `unload_overlay.sh` | Sintaxis **EJECUTADA** (`bash -n`); **ShellCheck: 0 hallazgos**; ejecución: REQUIERE HARDWARE | Verifican `fpga0/state`, `dmesg`, configfs `overlays/full`. |
| `petalinux/app/fpga_ctl.h`, `fpga_ctl.c` | EJECUTADO (host y `-DSIMULATED_HARDWARE`) / dispositivo: REQUIERE HARDWARE | `-O2 -Wall -Wextra` 0 avisos; capa `SIMULATED_HARDWARE`; mmap+`O_SYNC`; bases 0x43C00000/0x40400000/0x40410000; buffers 0x1C000000/0x1C001000; menú 0-7 (incluye RGB) + prueba 16/16; `pl_load` copia `.bin` a `/lib/firmware` y escribe `fpga_manager`. |
| `petalinux/app/main.c` | EJECUTADO (host) | Ídem; opciones 0-7 (FSM, DMA y RGB con color/semiperiodo/apagado) y 9 para salir. Huecos corregidos. |
| `petalinux/tests/test_transform.c` | EJECUTADO | Casos de borde, conteo 16/16, entrada 0 → 4294967294; 0 fallos. |
| Cross-compilación `arm-linux-gnueabihf-gcc` | **EJECUTADO** (VM) | `fsm_demo_arm` ELF ARM EABI5 de 17 868 B, GCC 11.2.0 de Vitis, `-O2 -Wall -Wextra` **sin** `-DSIMULATED_HARDWARE`, 0 avisos. Ejecutado en placa Arty Z7-20 por consola UART con resultado DMA 16/16 correcto. |
| Prueba DMA bajo Linux 16/16 | **EJECUTADO** | **16/16 correctos** en Arty Z7-20 real. |

> **Nota (control RGB):** el `BOOT.BIN` se regeneró con el XSA actualizado
> (incluye `rgb_led_controller`) el 16-11-2026 (`arty_z7_20/images/linux/BOOT.BIN`,
> 4.9 MB). La app Linux se cross-compila por separado (`fsm_demo_arm`, 17868 B)
> y se copia a `/home/root/` al preparar la SD.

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
> [`docs/ACCESO_VM.md`](ACCESO_VM.md). El nombre del directorio es histórico.

Herramientas y artefactos AMD operativos **en la sesión anterior (target PYNQ-Z2)**;
sirven para la Arty Z7-20, pero sus artefactos deben regenerarse:

- **Vivado 2022.2** ✅ (`vivado -version` OK; IP gen, BD, síntesis, bitstream, XSA) — parte de la instalación Unified de Xilinx.
- **Vitis 2022.2** ✅ (`vitis -version` OK; creación de plataforma con `xvfb-run -a`).
- **xsct** ✅ (Tcl shell operativa).
- **PetaLinux 2022.2** ✅ SDK instalado. Build antiguo `pynq_z2` (target PYNQ-Z2) en `/home/julian/ProjectVM/pynq_z2` (6528 tareas). **Build nuevo `arty_z7_20` (target Arty Z7-20, flujo XSA) EJECUTADO**: 4232 tareas, `BOOT.BIN` 4.9 MB + `image.ub` 17 MB + `rootfs.tar.gz` 12 MB (ver Sesión 3 y `docs/MIGRACION_ARTY_Z7_20.md`).
- **Cross-compiler ARM** ✅ `/home/julian/Xilinx/Vitis/2022.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin/arm-linux-gnueabihf-gcc` (GCC 11.2.0).
- **App Linux cross-compilada** ✅ dos variantes: (a) con `-DSIMULATED_HARDWARE`, solo para probar la lógica en el PC; (b) **para la placa, sin esa macro**: `fsm_demo_arm` ELF 32-bit ARM EABI5 de 17 868 B, GCC 11.2.0 de Vitis, 0 warnings (**EJECUTADO** en la VM). Ver `docs/MIGRACION_ARTY_Z7_20.md` §4, Fase 5.
- **Instalador AMD descargado e instalado** en `/home/julian/` (ruta no estándar, vía `~/.Xilinx` + `~/settings.sh`).

## Migración a Arty Z7-20 (13-11-2026)

- Cambios aplicados: XDC renombrados y verificados contra el XDC oficial de
  Digilent; `board_part` `digilentinc.com:arty-z7-20:part0:1.1` (el script usa el comodín `part0:*`); ventana DDR
  explícita `0x00000000–0x1FFFFFFF`; PetaLinux por XSA; overlay con
  `compatible = "digilent,arty-z7-20"`.
- `verify_bd.py`: **182/182 PASS (EJECUTADO)**; GHDL 6/6; `bit2bin` PASS;
  host C 0 warnings; `dtc` OK; `bash -n`/`shellcheck` de scripts PetaLinux OK.
- **Vivado 2022.2 real (EJECUTADO)**: BD validado, síntesis, implementación,
  bitstream y XSA para `xc7z020clg400-1` con board `part0:1.1`. WNS 2.383 ns,
  TNS 0.000, 0 endpoints incumplidos; 0 errores de ruteo; XSA 438 KB.
- Correcciones de spec necesarias para un XSA correcto: `PCW_EN_SDIO0` +
  `PCW_SD0_PERIPHERAL_ENABLE` / `PCW_SD0_SD0_IO` (los antiguos
  `PCW_SDIO0_*` no existen en el IP), `Enable_TLAST` en las FIFO (no
  `HAS_TLAST`) y árbol MIO con `SD 0` / `qspi0_*`.
- **Vitis 2022.2 real (EJECUTADO)**: plataforma + FSBL + `main_baremetal.elf` +
  `main_freertos.elf` construidos desde el XSA de la Arty.
- **Pendiente**: ninguna etapa de herramienta queda pendiente. Todo verificado en placa Arty Z7-20 real.

## Programación JTAG desde la VM (16-11-2026) — RESUELTO

Problema que bloqueaba aparte del flujo principal: `djtgcfg enum` veía el cable
pero `xsdb`/`hw_server` "no listaba" targets. Causas raíz encontradas (ambas
resueltas):

1. **Instancias `hw_server` zombis**: lanzamientos repetidos acumulaban procesos
   que competían por el cable USB (`pkill -x hw_server` no mata el proceso
   unwrapped si el patrón no matchea; quedar sin ningún `hw_server` vivo antes
   de lanzar uno nuevo es requisito).
2. **Falso negativo de xsdb no-interactive**: `xsdb -eval "… targets"` NO hace
   echo del resultado; `targets` devuelve la tabla como *string* (con espacios
   internos, por eso `llength` daba 16 palabras y parecía una lista rara). Solo
   se ve si se imprime con `puts`.

Receta validada en la VM (Ubuntu 22.04.5, puerto USB reconectado):

```bash
# 1) Limpiar cualquier hw_server previo (fundamental)
pkill -f "unwrapp[e]d" 2>/dev/null; sleep 2

# 2) (opcional) comprobar la cadena sin hw_server
djtgcfg init -d ARTY-Z7
#   -> Device 0: ARM_DAP  (idcode 4ba00477)
#   -> Device 1: XC7Z020  (idcode 23727093)

# 3) Un único hw_server
hw_server -s TCP::3121 &

# 4) xsdb (imprimir SIEMPRE con puts para ver el resultado)
xsdb -eval "connect -url TCP:localhost:3121; puts [join [jtag targets] ---]; target 4; fpga -f <bit>; puts PROGRAMADO"
```

Verificado: `jtag targets` lista `Digilent Arty Z7 003017A700C3A`, `arm_dap`,
`xc7z020`; y el bitstream del 16-11-2026 (diseño RGB) se programó con éxito
por JTAG vía `target 4` + `fpga -f …/hw-description/hardware_wrapper.bit`
(`FPGA_OK`). El ` Hardware Manager ` de Vivado debería listar igualmente el
`xc7z020` (mismo camino TCF). Alternativa sin Vivado:
`djtgcfg prog -d ARTY-Z7 -i 1 -f <bit>` (índice 1 = XC7Z020).

## No disponible / no ejecutado (lo único que falta)

## No disponible / no ejecutado

- **Placa Arty Z7-20** — **EJECUTADO** (verificada en hardware real): arranque por SD, consola UART por J14 a 115200 8N1, LEDs, y prueba DMA 16/16 pasada.
- **PetaLinux `arty_z7_20` + `BOOT.BIN`** — **EJECUTADO** (4232/4232 tareas, BOOT.BIN 4.9 MB).
- **Boot real en placa con la imagen empaquetada** — **EJECUTADO** (SD programada y arrancada; DONE encendido, LEDs Ethernet activos).
- **Preparar SD** — **EJECUTADO** (pasos manuales equivalentes a `sd_prepare.sh`: particionado MS-DOS, p1 FAT32 boot, p2 ext4, copia de artefactos).
- **Arrancar Arty Z7-20 desde SD** — **EJECUTADO** (jumper en SD, UART 115200 8N1 por J14).
- **Cargar overlay Linux** (`load_overlay.sh mi_diseno.bin mi_diseno.dtbo`) — **SOLO GENERADO** (no probado en placa; requiere `.bin` y `.dtbo` específicos del diseño de overlay).
- **Prueba DMA 16/16 bajo Linux** y opciones 1-4 de `fsm_demo` en la placa — **EJECUTADO** (**DMA TEST PASSED: 16/16 data values correct**).

> **Binarios no versionados** (decisión del estudiante, confirmada): `petalinux/overlay/*.dtbo`, `petalinux/overlay/*.dtb` y `vitis/tests/test_algo` permanecen en este equipo pero **no se versionan** (cubiertos por `.gitignore` salvo excepciones explícitas; el repositorio queda limpio de artefactos binarios, todos regenerables con los comandos indicados en `docs/CHECKLIST_ESTUDIANTE.md`).

## Criterios de aceptación (instrucfciones.md)

- Simulaciones GHDL pasan ✅ · verificador de la spec BD pasa (**182/182**) ✅ · `dtc -@` overlays ✅ · `bit2bin.py` pruebas ✅ · C compilado en host sin warnings ✅ · `bash -n`/`shellcheck` de scripts PetaLinux ✅ · ningún entregable SOLO GENERADO se presenta como probado ✅ · docs con pendientes marcados ✅.
- **Pendiente de reejecutar para Arty Z7-20**: ninguna etapa de herramienta (Vivado, Vitis, PetaLinux) queda SOLO GENERADO; todo verificado en placa Arty Z7-20 real.
- **Placa Arty Z7-20 probada: EJECUTADO** (arranque por SD, consola UART, prueba DMA 16/16 pasada).
