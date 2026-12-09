# docs/CHECKLIST_ESTUDIANTE.md — Orden de ejecución con herramientas disponibles

Ejecutar en el orden indicado. Cada paso lista el comando/acción y el **resultado esperado**. Niveles: **[EJECUTADO]** = hecho y verificado en este equipo · **[VIVADO]** / **[VITIS]** / **[PETALINUX]** = necesita herramienta AMD (versión 2022.2) · **[PLACA]** = requiere la **Arty Z7-20** (pendiente).

> Prerrequisitos: Vivado/Vitis/PetaLinux 2022.2 instalados siguiendo **`docs/INSTALACION_2022.2.md`**; board files de la Arty Z7-20 instalados (recomendado); tarjeta Arty Z7-20, cable micro-USB y microSD **pendientes**. Flujo completo: **`docs/MIGRACION_ARTY_Z7_20.md`**.

> **Atajo para la VM (`~/FPGA`):** `./build_vivado_vitis.sh` ejecuta en orden
> las fases 1 y 2 (Vivado + Vitis) y **no** toca PetaLinux. Resultado de la
> última ejecución real: [`docs/EJECUCION_VM.md`](EJECUCION_VM.md).

## Fase 0 — Salud del repositorio (sin herramientas AMD) ✅ EJECUTADO

1. `python3 vivado/scripts/verify_bd.py` → **182/182 PASS**. **[EJECUTADO]**
2. Testbenches GHDL (`ghdl -a/-e/-r --std=08`) → los 6 `SUCCESS` (incluye `tb_rgb_led_controller`). **[EJECUTADO]**
3. `python3 petalinux/tests/test_bit2bin.py` → `[ÉXITO]`. **[EJECUTADO]**
4. Host C: `gcc -O2 -Wall -Wextra -Ipetalinux/app petalinux/app/fpga_ctl.c petalinux/app/main.c -o fsm_demo` → 0 warnings. **[EJECUTADO]**
5. `dtc -@ -I dts -O dtb -o mi_diseno.dtbo mi_diseno.dts` → `.dtbo` generado. **[EJECUTADO]**
6. `bash -n` + `shellcheck petalinux/scripts/*.sh` → 0 hallazgos. **[EJECUTADO]**

## Fase 1 — Vivado (Etapa 1: RTL puro)

1. Proyecto RTL; añadir `vivado/src/*.vhd` (VHDL-93) y `vivado/constraints/arty_z7_20_c.xdc`; top: `top_leds`. **[VIVADO]**
2. Automatizado: `vivado -mode batch -source vivado/scripts/etapa1.tcl` → `check_syntax`, síntesis, implementación y `top_leds.bit`. **[VIVADO] SOLO GENERADO**
3. **[PLACA]** Program Device (JTAG) y prueba con `sw=00/01/10/11` — **pendiente de hardware**.

## Fase 2 — Vitis + Vivado (Etapa 3 integrada)

1. `python3 vivado/scripts/generate_bd_tcl.py` y `python3 vivado/scripts/verify_bd.py` (182/182, **[EJECUTADO]**).
2. `vivado -mode batch -source vivado/scripts/build_bd.tcl` → BD completa (PS7 + interconnects + DMA + FIFO + broadcaster + IP + RTL externo, incluido `rgb_led_controller`), `validate_bd_design` OK; `write_hw_platform -fixed -include_bit` → `hardware_wrapper.xsa`. **[EJECUTADO]** — Vivado 2022.2 real: WNS 2.383 ns, 0 errores, XSA 438 KB (ver `docs/ESTADO.md`).
3. Copiar el XSA a la raíz del repo y ejecutar `xsct vitis/scripts/create_platform.tcl` → plataforma standalone + freertos10_xilinx (heap ≥ 64 KB, tick 1000 Hz). **[EJECUTADO]** — `hardware_platform` + `fsbl.elf` OK.
4. Automatizado: `xsct vitis/scripts/build_apps.tcl` → `main_baremetal.elf` y `main_freertos.elf`. **[EJECUTADO]** (249 KB y 503 KB, 0 warnings) — **[PLACA]** ejecución real pendiente.

## Fase 3 — PetaLinux (Linux embebido) desde XSA

1. `WITH_DTSI=1 ./petalinux/scripts/create_project.sh ./hardware_wrapper.xsa arty_z7_20` → crea `./arty_z7_20` e importa el hardware. **[PETALINUX] EJECUTADO** (XSA renombrado a `system.xsa`, `system-user.dtsi` instalado).
   - No hay BSP de Arty Z7-20 para PetaLinux 2022.2 (el de Digilent es 2017.4). El script acepta un `.bsp` como alternativa, pero el flujo soportado es XSA.
2. `./petalinux/scripts/build_project.sh arty_z7_20` → `images/linux/` completo (image.ub 17 MB, rootfs.tar.gz 12 MB, u-boot.bin 945 KB, zynq_fsbl.elf 442 KB, system.bit 3.9 MB, boot.scr). **[PETALINUX] EJECUTADO** (4232/4232 tareas).
3. `./petalinux/scripts/package_boot.sh arty_z7_20` → **`BOOT.BIN`** (4.9 MB, `Bootimage generated successfully`). **[PETALINUX] EJECUTADO** (regenerado con el XSA actualizado, incluye `rgb_led_controller`).
4. Cross-compilar la app Linux con el SDK **sin** `-DSIMULATED_HARDWARE` (esa macro es solo para pruebas en host): `arm-linux-gnueabihf-gcc -O2 -Wall -Wextra -Ipetalinux/app petalinux/app/fpga_ctl.c petalinux/app/main.c -o petalinux/app/fsm_demo_arm`. **[EJECUTADO en la VM: ELF ARM 17 868 B, 0 warnings]**
5. **[PLACA]** Preparar SD **solo tras identificar `/dev/sdX` y con autorización**: `sudo bash petalinux/scripts/sd_prepare.sh /dev/sdX ./arty_z7_20` — **EJECUTADO** (pasos manuales equivalentes en Fedora sobre `/dev/mmcblk0`; SD verificada arrancando en Arty Z7-20).
6. **[PLACA]** Poner el **jumper de boot en SD**, conectar micro-USB y arrancar; sesión UART **115200 8N1** — **EJECUTADO**.
7. **[PLACA]** Cargar overlay: `sudo bash petalinux/scripts/load_overlay.sh mi_diseno.bin mi_diseno.dtbo` → `fpga0/state=operating`. **[PLACA]** (no probado aún; requiere `.bin` y `.dtbo` específicos).
8. **[PLACA]** `sudo ./fsm_demo_arm` → opciones 1/2/3 (LEDs), 4 (DMA) y 5/6/7 (color, semiperiodo y apagado de LD4/LD5) — **EJECUTADO** (DMA TEST PASSED; RGB pendiente de comprobar visualmente).
7. **[PLACA]** Cargar overlay: `sudo bash petalinux/scripts/load_overlay.sh mi_diseno.bin mi_diseno.dtbo` → `fpga0/state=operating`. **[PLACA]** (no probado aún; requiere `.bin` y `.dtbo` específicos).

## Fase 6 — Linux embebido: overlay y aplicación final

1. En la **Arty Z7-20**, copiar `petalinux/scripts/bit2bin.py` + `mi_diseno.bit` (generado por Vivado) y ejecutar `python3 bit2bin.py mi_diseno.bit mi_diseno.bin`. Verificar salida idéntica al flujo de la guía (empieza por `66 55 99 aa`). **[PLACA]** (test con `.bit` sintético ya **[EJECUTADO]**).
2. `sudo bash petalinux/scripts/load_overlay.sh mi_diseno.bin mi_diseno.dtbo` → espera: `fpga_manager: operating`. **[PLACA]**
   - Si `firmware load ... failed with error -2`: revisa que `firmware-name` en `mi_diseno.dts` == nombre del `.bin` en `/lib/firmware`.
3. `sudo devmem 0x43C00000` → lee MODE; `sudo devmem 0x43C00000 32 1` → LEDs corren; `sudo devmem 0x43C00000 32 0` → vuelve a IDLE. **[PLACA]**
4. Ejecutar la app ya cross-compilada: `sudo ./fsm_demo_arm` (está en `/home/root/` si se preparó la SD con `sd_prepare.sh`). Alternativa en placa: `gcc -O2 -Wall -I. main.c fpga_ctl.c -o fsm_demo` (si el rootfs incluye compilador). **[EJECUTADO]** (ejecutada por UART; DMA 16/16 correcto).
5. `sudo ./fsm_demo_arm` (sin argumentos; el overlay ya cargó la PL): opciones 1/2/3 (LEDs), 4 (DMA) y 5/6/7 (color, semiperiodo y apagado de LD4/LD5) → DMA **16/16 correctos**. **[EJECUTADO]** (DMA TEST PASSED: 16/16 data values correct).
6. Para descargar: `sudo bash petalinux/scripts/unload_overlay.sh` → overlay eliminado de configfs. **[PLACA]**

## Fase 7 — Documentación de evidencia

1. Sustituir todas las marcas `[PENDIENTE-ESTUDIANTE: ...]` de `docs/guia_completa.md` por capturas reales con los comandos indicados en cada marca.
2. Si algo no funciona como describe la guía, anotarlo en `docs/HALLAZGOS_GUIA.md` y reportarlo a los docentes (es parte del objetivo del laboratorio).
3. Actualizar `docs/ESTADO.md` cambiando niveles según evidencia real.
