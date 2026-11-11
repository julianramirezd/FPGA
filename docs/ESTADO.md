# docs/ESTADO.md — Estado final de entregables

**Leyenda de verificación** (según `instrucfciones.md`):
- **EJECUTADO**: corrido en este equipo y pasó.
- **SOLO GENERADO**: depende de herramientas AMD (Vivado / Vitis / xsct / PetaLinux) no disponibles; sigue la guía pero no se probó.
- **REQUIERE HARDWARE**: placa PYNQ-Z1, UART, SD, LEDs, `/dev/mem`, etc.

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
| `vivado/constraints/pynq_c.xdc` / `pynq_bd.xdc` | SOLO GENERADO / pines **sin verificar** | XDC basado en el template de la PYNQ-Z1 Rev. C del docente (consistente con la guía); **no** se pudo verificar contra el XDC maestro oficial (búsqueda web HTTP 402; URLs raw 404). Coherencia Etapa 1 vs Etapa 3 documentada. |
| `vivado/scripts/etapa1.tcl` (check_syntax, síntesis, bitstream) | SOLO GENERADO | Sigue la guía; no ejecutado (sin Vivado). |
| `vivado/ip_repo/RegisterControl_leds_1_0/**` (IP a mano, imitando template Vivado) | VHDL/TB: EJECUTADO · empaquetado: SOLO GENERADO | El RTL pasa simulación GHDL; `package_ip.tcl` y el empaquetado IP (xilinx.com:user:RegisterControl_leds:1.0) no se ejecutaron. |
| `vivado/spec/bd_spec.json` | EJECUTADO | Datos estructurados (parámetros/conexiones/direcciones 0x43C00000 / 0x40400000 / 0x40410000). |
| `vivado/scripts/build_bd.tcl` (generado por `generate_bd_tcl.py`) | SOLO GENERADO | Generado desde la spec; no validado por Vivado. |
| `vivado/scripts/verify_bd.py` | EJECUTADO | **72/72 comprobaciones PASS** (celdas, parámetros, interfaces, nets discretas, direcciones, reloj/reset). Valida fidelidad a la guía, no aceptación de Vivado. |
| `vivado/scripts/package_ip.tcl` | SOLO GENERADO | No ejecutado. |

## Sesión 2 — Software en Vitis

| Entregable | Nivel | Detalle |
|---|---|---|
| `vitis/scripts/create_platform.tcl` (xsct: standalone + freertos10_xilinx, tick 1000 Hz, heap ≥ 64 KB) | SOLO GENERADO | No ejecutado (sin xsct). |
| `vitis/baremetal/main_baremetal.c` | EJECUTADO (host y arm-none-eabi) / .elf SOLO GENERADO | `gcc -fsyntax-only -Ivitis/tests/stubs` → 0 avisos. Con `arm-none-eabi-gcc` 15.2.0 + newlib 4.5.0 local → objeto `-O2 -Wall -Wextra` **sin avisos**. Binario ejecutable en placa requiere Vitis + placa (no se enlazó: los stubs no son el BSP real). |
| `vitis/freertos/main_freertos.c` | EJECUTADO (host y arm-none-eabi) / .elf SOLO GENERADO | Ídem. uart_rx prio 3, cli prio 2, heartbeat prio 1 (`main_freertos.c:524-526`). |
| `vitis/tests/stubs/*.h` (xil_io, xil_cache, xparameters, xuartps*, FreeRTOS, task, queue, xil_printf, sleep, xil_types) | EJECUTADO | Stubs **propios** (no de Xilinx); solo para `-fsyntax-only`. |
| `vitis/tests/test_algo.c` (+ ejecutable `test_algo`) | EJECUTADO | x+5/x−2, 0→4294967294, 1→6, 2→0, 3→8, overflow wrap; 16/16; inyección de 3 errores detectada. |
| Cross-compilación `arm-none-eabi-gcc` | NO EJECUTADO | Compilador presente (15.2.0) pero sysroot/newlib incompleto (`include_next <stdint.h>` falla en `arm-none-eabi`). `gcc` host usado como verificación sintáctica. |
| Prueba DMA 16/16 en hardware | REQUIERE HARDWARE | No ejecutada (sin placa). |

## Sesión 3 — Linux embebido

| Entregable | Nivel | Detalle |
|---|---|---|
| `petalinux/scripts/create_project.sh`, `build_project.sh`, `package_boot.sh` | SOLO GENERADO (sintaxis bash: **EJECUTADO** con `bash -n`; **ShellCheck 0.11.0: 0 hallazgos**) | No ejecutados (sin PetaLinux 2022.2). |
| `petalinux/scripts/sd_prepare.sh` | SOLO GENERADO (`bash -n` y **ShellCheck: 0 hallazgos**); **NUNCA EJECUTADO** | Sigue la guía; particiona/formatea SD. Regla: scripts de SD solo se generan; requieren autorización explícita del estudiante y dispositivo SD seguro. |
| `petalinux/scripts/bit2bin.py` | EJECUTADO | Pruebas con `.bit` sintético (cabecera a/b/c/d/e, sync AA 99 55 66 → salida empieza 66 55 99 aa, sin texto legible) y negativos (assert en clave `b` corrupta y `e` ausente). Repetir con `.bit` real si se obtiene. |
| `petalinux/tests/test_bit2bin.py` | EJECUTADO | Suite completa PASS. |
| `petalinux/overlay/mi_diseno.dts` → `mi_diseno.dtbo` | EJECUTADO (`dtc -@`) | target-path `/fpga-full` + firmware-name según guía. El `.dtbo` es regenerable. |
| `petalinux/overlay/test_reserved_memory.dts` → `.dtb` | EJECUTADO (`dtc -@`) | Nodo `reserved-memory` con `no-map` en `0x1C000000` (1 MB). Entregado `system-user.dtsi` para PetaLinux. |
| `petalinux/scripts/load_overlay.sh`, `unload_overlay.sh` | Sintaxis **EJECUTADA** (`bash -n`); **ShellCheck: 0 hallazgos**; ejecución: REQUIERE HARDWARE | Verifican `fpga0/state`, `dmesg`, configfs `overlays/full`. Instalación permanente de ShellCheck: `sudo dnf install ShellCheck`. |
| `petalinux/app/fpga_ctl.h`, `fpga_ctl.c` | EJECUTADO (host y `-DSIMULATED_HARDWARE`) / dispositivo: REQUIERE HARDWARE | `gcc -O2 -Wall -Wextra` → 0 errores y **0 avisos**; capa `#ifdef SIMULATED_HARDWARE` permite sustituir `/dev/mem` por memoria simulada; mmap + `O_SYNC`, bases 0x43C00000/0x40400000/0x40410000, buffers 0x1C000000/0x1C001000; menú 1-4 + prueba 16/16. `pl_load` copia el `.bin` a `/lib/firmware` y escribe `fpga_manager`. |
| `petalinux/app/main.c` | EJECUTADO (host) | Ídem; opciones 0-4 y 9 (`dma_test` 16 enteros). Huecos corregidos (`FSM_RIGHT`/`fsm_set_mode`). |
| `petalinux/tests/test_transform.c` | EJECUTADO | Reutiliza `transform_expected()` real (compilando `fpga_ctl.c` con `-DSIMULATED_HARDWARE`): casos de borde, conteo 16/16, entrada 0 → 4294967294. 0 fallos. |
| Cross-compilación `arm-linux-gnueabihf-gcc` | NO EJECUTADO | No existe `arm-linux-gnueabihf-gcc` en los repos de esta Fedora 45; `gcc-arm-linux-gnu` existe pero **no hay glibc para el target** en los repos (`glibc-arm-linux-gnu` no empaquetado; verificado con `dnf search`) → imposible compilar la app POSIX para ARM aquí. Verificación en host con `-O2 -Wall -Wextra` ya realizada (0 avisos). |
| Prueba DMA bajo Linux 16/16 | REQUIERE HARDWARE | No ejecutada. |

## Documentación

| Entregable | Nivel | Detalle |
|---|---|---|
| `docs/guia_completa.md` | EJECUTADO (redacción) | Guía completa con los 4 bloques `[Código: ...]` rellenos con el código real ya corregido; 26 marcas `[Captura/Resultado/Foto]` convertidas en `[PENDIENTE-ESTUDIANTE: qué capturar, con qué herramienta y qué debe verse]`. **Ninguna captura inventada.** |
| `docs/CHECKLIST_ESTUDIANTE.md` | EJECUTADO | Orden de ejecución con herramientas reales. |
| `docs/respuestas.md` | EJECUTADO (borrador) | 15 respuestas razonadas con citas `archivo:línea`; lo dependiente de medición/hardware va marcado. |
| `docs/ERRORES_INTENCIONALES.md` | EJECUTADO | Registro exhaustivo (incl. líneas 150/156/159/168 de `fpga_ctl.c`). |
| `docs/HALLAZGOS_GUIA.md` | EJECUTADO | Inconsistencias y observaciones de entorno/guía actualizadas. |

## No disponible / no ejecutado en este equipo

- Vivado, Vitis, xsct, PetaLinux 2022.2 → todo lo que los usa queda **SOLO GENERADO** / **REQUIERE HARDWARE**.
- `arm-linux-gnueabihf-gcc`: no empaquetado (y `gcc-arm-linux-gnu` existe pero sin glibc para el target en los repos).
- `arm-none-eabi-gcc` **funcional** con newlib 4.5.0 (cabeceras y compilación `-O2` de ambos programas, 0 avisos): los RPM se descargaron e instalaron **localmente en /tmp/opencode** (no hay sudo con contraseña en esta sesión). Para el equipo: `sudo dnf install arm-none-eabi-newlib`.
- `shellcheck`: **ejecutado** en esta sesión (v0.11.0, instalación local desde RPM de Fedora en /tmp/opencode; **0 hallazgos** en los 6 scripts). Instalación permanente: `sudo dnf install ShellCheck`.
- `yosys` ghdl plugin (ausente; sin paquete Fedora).
- Acceso web confiable para verificación de pines (HTTP 402 / URL 404).
- Placa PYNQ-Z1, UART, SD, LEDs.

> **Binarios no versionados** (decisión del estudiante, confirmada): `petalinux/overlay/*.dtbo`, `petalinux/overlay/*.dtb` y `vitis/tests/test_algo` permanecen en este equipo pero **no se versionan** (cubiertos por `.gitignore` salvo excepciones explícitas; el repositorio queda limpio de artefactos binarios, todos regenerables con los comandos indicados en `docs/CHECKLIST_ESTUDIANTE.md`).

## Criterios de aceptación (instrucfciones.md)

- Simulaciones GHDL pasan ✅ · verificador de la spec BD pasa (72/72) ✅ · C compilado en host sin warnings ✅ · `bit2bin.py` supera pruebas ✅ · `dtc -@` compila los overlays ✅ · ningún entregable SOLO GENERADO se presenta como probado ✅ · docs con pendientes marcados ✅.
