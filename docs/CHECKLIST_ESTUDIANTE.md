# docs/CHECKLIST_ESTUDIANTE.md — Orden de ejecución con herramientas disponibles

Ejecutar en el orden indicado. Cada paso lista el comando/acción y el **resultado esperado**. Niveles: **[EJECUTABLE-AQUÍ]** = ya verificado en este equipo · **[VIVADO]** / **[VITIS]** / **[PETALINUX]** = requiere la herramienta AMD · **[PLACA]** = requiere la PYNQ-Z1.

> Prerrequisitos: Vivado/Vitis/PetaLinux 2022.2 instalados en la VM KVM `~/VMs/pynq-z1-2022.2/` siguiendo **`docs/INSTALACION_2022.2.md`**; licencia Standard (gratis); hardware PYNQ-Z1 **pendiente** en este momento.

## Fase 0 — Salud del repositorio (sin herramientas AMD)

1. `python3 vivado/scripts/verify_bd.py` → **72/72 PASS**. **[EJECUTABLE-AQUÍ]**
2. Testbenches GHDL (`ghdl -a/-e/-r --std=08`, ver `docs/ESTADO.md` nota metodológica) → los 5 `SUCCESS`. **[EJECUTABLE-AQUÍ]**
3. `python3 petalinux/tests/test_bit2bin.py` → `[ÉXITO]`. **[EJECUTABLE-AQUÍ]**
4. Host C: `gcc -O2 -Wall -Wextra -Ipetalinux/app petalinux/app/fpga_ctl.c petalinux/app/main.c -o fsm_demo` → compila sin warnings; `petalinux/tests/test_transform` → `[EXITO]`. **[EJECUTABLE-AQUÍ]**
5. `dtc -@ -I dts -O dtb -o mi_diseno.dtbo mi_diseno.dts` → `.dtbo` generado. **[EJECUTABLE-AQUÍ]**

## Fase 1 — Vivado (Etapa 1: RTL puro)

1. Crear proyecto RTL; añadir `vivado/src/*.vhd` (VHDL-93) y `vivado/constraints/pynq_c.xdc`; módulo top: `top_leds`. **[VIVADO]**
2. `check_syntax` en consola Tcl → sin errores. (Si en tu versión el comando es distinto, corrígelo en la guía — ver `docs/HALLAZGOS_GUIA.md`.) **[VIVADO]**
3. Run Synthesis → Run Implementation → Generate Bitstream. Esperado: sin latches inesperados (todos los registros tienen reset/assign por defecto), bitstream `top_leds.bit`. **[VIVADO]**
4. Hardware Manager → Program Device. **[PLACA]** Resultado esperado:
   - `sw=00` → un LED fijo (IDLE).
   - `sw=01` / `sw=10` → LEDs corren a izquierda/derecha a ~4 pasos/s (16 casos/s / 250 ms por paso).
   - `sw=11` → LEDs copian `btn`.
5. Evidencia: capturar `check_syntax`, DRC/síntesis sin errores y foto de LEDs → anexar a `docs/guia_completa.md` en las marcas `[PENDIENTE-ESTUDIANTE]`.

## Fase 2 — Vivado (Etapa 2: IP AXI-Lite)

1. Tools → Create and Package New IP → New AXI4 peripheral: nombre `RegisterControl_leds`, Lite/esclavo/32 bits/4 registros. **[VIVADO]**
2. Sobrescribir con el RTL de `vivado/ip_repo/RegisterControl_leds_1_0/hdl/` (ya corregido y simulado): `RegisterControl_leds_v1_0.vhd` (puertos `mode`/`val`) y `RegisterControl_leds_v1_0_S00_AXI.vhd` (lógica de usuario `slv_reg0→mode`, `slv_reg1→val`). **[VIVADO]**
3. Re-Package IP; añadir `vivado/ip_repo` como IP repository en el proyecto. **[VIVADO]**
4. Verificación de humo (opcional): testbench GHDL ya pasa (`tb_axi_lite`). **[EJECUTABLE-AQUÍ]**

## Fase 3 — Vivado (Etapa 3: Block Design con DMA)

1. Generar BD desde la spec: `python3 vivado/scripts/generate_bd_tcl.py` (produce `build_bd.tcl`), revisar con `verify_bd.py`. **[EJECUTABLE-AQUÍ]**
2. En Vivado: `source vivado/scripts/build_bd.tcl` → crea `hardware` con: Zynq PS7 (FCLK 100 MHz, GP0 M/S), `rst_ps7_0_100M`, interconnects, `RegisterControl_leds_0`, 2× `axi_dma` (una MM2S, una S2MM), 2× FIFO depth 16, `axis_broadcaster_0`, `stream_transform_0`, `fsm_controller_0`, `tick_generator_0` (100 MHz / 125 ms). **[VIVADO]**
3. `validate_bd_design` → sin errores. Revisar Address Editor: `RegisterControl_leds` 0x43C00000; DMA MM2S 0x40400000; DMA S2MM 0x40410000; DDR GP0 0x00000000. **[VIVADO]**
4. `make_wrapper` (o `make_wrapper -files [get_files ...bd] -top`), síntesis, implementación, bitstream. **[VIVADO]**
5. `write_hw_platform -fixed -include_bit -force hardware_wrapper.xsa`. Esperado: fichero `hardware_wrapper.xsa`. **[VIVADO]**
6. Prueba en placa (opcional en esta fase): programar y verificar `tick` en `tick` port y LEDs en `led[3:0]`. **[PLACA]**

## Fase 4 — Vitis (standalone y FreeRTOS)

1. Vitis 2022.2 → Create Platform from `hardware_wrapper.xsa`; dominio `standalone` en `ps7_cortexa9_0`; compilar. Esperado: `.xpfm` válido. **[VITIS]**
2. App `baremetal`: copiar `vitis/baremetal/main_baremetal.c` como `main.c`; compilar. Esperado: `.elf` sin errores. **[VITIS]**
3. ELF → placa vía JTAG; UART 115200 8N1:
   - Menú básico: opciones 1/2/3 (LEDs derecha/izquierda/VALUE). **[PLACA]**
   - Opción 4: introducir 16 enteros → debe reportar **16/16 correctos** (entrada 0 → 4294967294). **[PLACA]**
4. Añadir dominio `freertos10_xilinx` a la plataforma; verificar BSP: tick = 1000 Hz, heap ≥ 64 KB; recompilar. **[VITIS]**
5. App FreeRTOS: copiar `vitis/freertos/main_freertos.c`; compilar; programar. **[VITIS]** Prueba **[PLACA]**: opción 5 varias veces con pausas → el contador Heartbeat sigue creciendo (ninguna tarea bloquea).

## Fase 5 — PetaLinux (Linux embebido)

1. Fuente del entorno: `source /opt/petalinux/2022.2/settings.sh` (ajustar ruta). **[PETALINUX]**
2. `bash petalinux/scripts/create_project.sh /ruta/a/pynq_z1.bsp` → proyecto `./pynq_z1`. **[PETALINUX]**
3. (Opcional, Fase 5 heredada) copiar `petalinux/overlay/system-user.dtsi` al árbol (`project-spec/meta-user/recipes-bsp/device-tree/files/system-user.dtsi`) añadiendo el nodo `reserved-memory` (+ `&fpga_full` si aplica según guía). Rebuild. **[PETALINUX]**
4. `bash petalinux/scripts/build_project.sh pynq_z1` → `petalinux-build` sin errores; `images/linux/` con `BOOT.BIN`, `image.ub`, `rootfs.tar.gz`, `boot.scr`. **[PETALINUX]**
5. `bash petalinux/scripts/package_boot.sh pynq_z1` → `BOOT.BIN` con FSBL+bit+U-Boot. **[PETALINUX]**
6. Preparar SD (**solo tras verificar `/dev/sdX` y contar con autorización explícita**): `sudo bash petalinux/scripts/sd_prepare.sh /dev/sdX ./pynq_z1`. Esperado: partición FAT32 BOOT + ext4 rootfs montadas y copiadas; tarjeta desmontable. **Nunca ejecutar sobre el disco del sistema.** **[PETALINUX] [PLACA]**
7. Arrancar PYNQ-Z1 desde SD; sesión UART 115200. Login `petalinux` / (según BSP). **[PLACA]**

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
