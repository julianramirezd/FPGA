# docs/CHECKLIST_ESTUDIANTE.md — Orden de ejecución con herramientas disponibles

Ejecutar en el orden indicado. Cada paso lista el comando/acción y el **resultado esperado**. Niveles: **[EJECUTADO]** = hecho y verificado en la VM · **[VIVADO]** / **[VITIS]** / **[PETALINUX]** = necesita herramienta AMD (ya instaladas en la VM; pasos realizados) · **[PLACA]** = requiere la PYNQ-Z2 (pendiente).

> Prerrequisitos: Vivado/Vitis/PetaLinux 2022.2 instalados en la VM `~/VMs/pynq-z2-2022.2/` siguiendo **`docs/INSTALACION_2022.2.md`**; tarjeta PYNQ-Z2 **pendiente**; hardware-USB aún no conectado.

## Fase 0 — Salud del repositorio (sin herramientas AMD) ✅ EJECUTADO

1. `python3 vivado/scripts/verify_bd.py` → **150/150 PASS**. **[EJECUTADO]**
2. Testbenches GHDL (`ghdl -a/-e/-r --std=08`) → los 5 `SUCCESS`. **[EJECUTADO]**
3. `python3 petalinux/tests/test_bit2bin.py` → `[ÉXITO]`. **[EJECUTADO]**
4. Host C: `gcc -O2 -Wall -Wextra -Ipetalinux/app petalinux/app/fpga_ctl.c petalinux/app/main.c -o fsm_demo` → 0 warnings. **[EJECUTADO]**
5. `dtc -@ -I dts -O dtb -o mi_diseno.dtbo mi_diseno.dts` → `.dtbo` generado. **[EJECUTADO]**
6. PetaLinux SDK instalado; `petalinux-util --version` OK. **[EJECUTADO]**

## Fase 1 — Vivado (Etapa 1: RTL puro) — pendiente de ejecución real

1. Proyecto RTL; añadir `vivado/src/*.vhd` (VHDL-93) y `vivado/constraints/pynq_c.xdc`; top: `top_leds`. **[VIVADO]**
2. `check_syntax` → sin errores; sintaxis VHDL-93 ya confirmada vía testbenches GHDL y vía BD de la Fase 2/3. **[VIVADO]**
3. Síntesis → Implementation → Bitstream. Bitstream del BD generado en VM (**0 errores**); RTL `top_leds.vhd` sintetizado como parte del BD. **[VIVADO]**
4. **[PLACA]** Program Device y prueba con `sw=00/01/10/11` — **pendiente de hardware**.
5. Evidencia definitiva: capturas aquí (Etapa 1) pendientes en VM; lo que ya está hecho y verificable sin placa es GHDL + BD.

## Fase 2 — Vitis + Vivado (Etapa 3 integrada) ✅ EJECUTADO

1. `vivado -mode batch -source vivado/scripts/build_bd.tcl` en la VM → BD completa (PS7+ interconnects + DMA + FIFO + broadcaster + IP + RTL externo), `validate_bd_design` **OK**; `write_hw_platform -fixed -include_bit` → `~/ProjectVM/hardware_wrapper.xsa`. **[VIVADO] EJECUTADO**
2. Dominio standalone + freertos10_xilinx en PS7 cortexa9_0; compilación OK (heap ≥ 64 KB, tick 1000 Hz). **[VITIS] EJECUTADO**
3. App `main_baremetal.elf` compilado en VM. **[VITIS] EJECUTADO** — **[PLACA]** prueba real pendiente.
4. App `main_freertos.elf` compilado en VM. **[VITIS] EJECUTADO** — **[PLACA]** prueba real pendiente.

## Fase 3 — PetaLinux (Linux embebido) ✅ EJECUTADO (hasta SD, sin placa)

1. `petalinux-create -t project -s ~/pynq_z1.bsp -n pynq_z2` → proyecto `pynq_z2` OK. **[PETALINUX] EJECUTADO**
2. `petalinux-build` → `images/linux/` completo (image.ub, BOOT.BIN, rootfs.tar.gz, u-boot.bin, zynq_fsbl.elf). **[PETALINUX] EJECUTADO**
3. `petalinux-package --boot --fsbl zynq_fsbl.elf --fpga system.bit --u-boot --force` → **`BOOT.BIN` generado**. **[PETALINUX] EJECUTADO**
4. Cross-compilar app de Linux con el SDK de PetaLinux: `/home/julian/Xilinx/Vitis/2022.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin/arm-linux-gnueabihf-gcc -O2 -Wall -Wextra -DSIMULATED_HARDWARE fpga_ctl.c main.c -o fsm_demo_arm` → ELF 32-bit ARM, 0 warnings. **[PETALINUX] EJECUTADO**
5. **[PETALINUX][PLACA]** Preparar SD **solo tras identificar `/dev/sdX` y con autorización**: `sudo bash petalinux/scripts/sd_prepare.sh /dev/sdX ./pynq_z2` — pendiente hardware.
5. Arrancar PYNQ-Z2 desde SD; sesión UART 115200. **[PLACA]** pendiente.
6. Cargar overlay Linux: `sudo bash petalinux/scripts/load_overlay.sh mi_diseno.bin mi_diseno.dtbo` → `fpga0/state=operating`. **[PLACA]** pendiente.
7. `sudo ./fsm_demo` → opciones 1/2/3 (LEDs) y opción 4 → **16/16 correctos**. **[PLACA]** pendiente.

## Fase 6 — Linux embebido: overlay y aplicación final

1. En la placa, copiar `petalinux/scripts/bit2bin.py` + `mi_diseno.bit` (generado por Vivado) y ejecutar `python3 bit2bin.py mi_diseno.bit mi_diseno.bin`. Verificar salida idéntica al flujo de la guía (empieza por `66 55 99 aa`). **[PLACA]** (test con `.bit` sintético ya **[EJECUTABLE-AQUÍ]**).
2. `sudo bash petalinux/scripts/load_overlay.sh mi_diseno.bin mi_diseno.dtbo` → espera: `fpga_manager: operating`. **[PLACA]**
   - Si `firmware load ... failed with error -2`: revisa que `firmware-name` en `mi_diseno.dts` == nombre del `.bin` en `/lib/firmware`.
3. `sudo devmem 0x43C00000` → lee MODE; `sudo devmem 0x43C00000 32 1` → LEDs corren; `sudo devmem 0x43C00000 32 0` → vuelve a IDLE. **[PLACA]**
4. Compilar app en la placa: `gcc -O2 -Wall main.c fpga_ctl.c -o fsm_demo` → sin errores. **[PLACA]**
5. `sudo ./fsm_demo` (sin argumentos; el overlay ya cargó la PL): opciones 1/2/3 (LEDs) y opción 4 → **16/16 correctos**. **[PLACA]**
6. Para descargar: `sudo bash petalinux/scripts/unload_overlay.sh` → overlay eliminado de configfs. **[PLACA]**

## Fase 7 — Documentación de evidencia

1. Sustituir todas las marcas `[PENDIENTE-ESTUDIANTE: ...]` de `docs/guia_completa.md` por capturas reales con los comandos indicados en cada marca.
2. Si algo no funciona como describe la guía, anotarlo en `docs/HALLAZGOS_GUIA.md` y reportarlo a los docentes (es parte del objetivo del laboratorio).
3. Actualizar `docs/ESTADO.md` cambiando niveles según evidencia real.
