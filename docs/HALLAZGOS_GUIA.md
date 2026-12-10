# Hallazgos e Inconsistencias de la Guía del Estudiante

Este documento registra los hallazgos técnicos, inconsistencias, aclaraciones y decisiones de diseño detectadas durante el análisis minucioso de la guía del laboratorio.

---

### 1. Convención y Nomenclatura de Bloques AXI DMA (`reception` vs `transmission`)
- **Descripción en la guía:**
  - `axi_dma_reception` (dirección base `0x40400000`): Se configura con canal Scatter-Gather desactivado, canal S2MM desactivado y canal MM2S activado.
  - `axi_dma_transmission` (dirección base `0x40410000`): Se configura con canal Scatter-Gather desactivado, canal MM2S desactivado y canal S2MM activado.
- **Análisis:**
  En terminología estándar de Xilinx AXI DMA:
  - **MM2S** (Memory-Mapped to Stream): Lee de memoria DRAM y transmite al flujo AXI-Stream.
  - **S2MM** (Stream to Memory-Mapped): Recibe del flujo AXI-Stream y escribe en memoria DRAM.
  El docente llamó `axi_dma_reception` al bloque que lee de DDR (MM2S) porque desde el punto de vista del pipeline FPGA "recibe" datos desde la memoria central, y `axi_dma_transmission` al bloque que escribe en DDR (S2MM) porque "transmite" los resultados hacia la memoria.
  En el código C (`fpga_ctl.c`, `main_baremetal.c`, `main_freertos.c`):
  `dma_tx` se asocia a `0x40400000` (MM2S) y `dma_rx` se asocia a `0x40410000` (S2MM).
- **Resolución:**
  Se mantiene rigurosamente el mapa de direcciones (`0x40400000` para MM2S y `0x40410000` para S2MM) y los nombres de instancias del diagrama de bloques solicitados en la tabla de parámetros de la guía.

---

### 2. Polaridad del Reset (`rst` / `peripheral_aresetn`)
- **Descripción en la guía:**
  La guía no define explícitamente en el texto si `rst` es activo en alto o en bajo.
- **Análisis:**
  - En `tick_generator.vhd`: `if rst = '0' then count <= 0; tick_reg <= '0';`
  - En `fsm_controller.vhd`: `if rst = '0' then state <= IDLE; ...`
  - En `top_leds.vhd`: `port map (clk => sysclk, rst => '1', ...)`
  - En el Block Design (Etapa 3): Se conecta a `rst_ps7_0_100M/peripheral_aresetn`.
- **Resolución:**
  El reset en toda la lógica de usuario es **activo en bajo (`'0'`)**, perfectamente compatible con la salida de reset síncrono del periférico AXI del PS (`peripheral_aresetn`).

---

### 3. Comando Tcl `check_syntax` en Vivado
- **Descripción en la guía:**
  La guía indica: *"en la consola Tcl de Vivado ejecuta check_syntax [...] Este comando no se probó al preparar la guía: si en tu versión de Vivado es distinto, corrígelo aquí."*
- **Análisis:**
  En Vivado 2022.2 la sintaxis real es `check_syntax -fileset <fileset>` (`-filesets` en plural **no** existe y produce `Unknown option '-filesets'`; verificado en la VM).
- **Resolución:**
  En el script automatizado `vivado/scripts/etapa1.tcl` se usa `check_syntax -fileset sources_1` y se añade además verificación completa mediante síntesis (`synth_design -top top_leds -part xc7z020clg400-1`). La primera ejecución en la VM falló por el plural; corregido y reejecutado.

---

### 4. Mapeo de Restricciones XDC (Etapa 1 vs Etapa 3)
- **Descripción en la guía:**
  En el XDC original (hoy `vivado/constraints/arty_z7_20_c.xdc`), los puertos de entrada manual (`sw`, `btn`, `sysclk`) vienen comentados por defecto en el archivo base del docente.
- **Análisis:**
  La Etapa 1 requiere estos puertos para probar en la placa el módulo `top_leds`. Por el contrario, la Etapa 3 utiliza el reloj interno de 100 MHz del Zynq (`FCLK_CLK0`) y el control se realiza mediante registros AXI-Lite, de modo que `sysclk`, `sw` y `btn` deben comentarse para evitar errores en `validate_bd_design` o en la implementación de Vivado.
- **Resolución:**
  Se crearon dos configuraciones de restricciones claramente separadas y documentadas en `vivado/constraints/`.

---

### 5. Región de Memoria DMA no reservada en Linux (`/dev/mem`)
- **Descripción en la guía:**
  Los buffers de DMA se fijaron en `0x1C000000` y `0x1C001000`. Sin embargo, el kernel Linux del BSP de PetaLinux reconoce todo el rango `0x00000000 - 0x1FFFFFFF` (512 MB) como System RAM.
- **Análisis:**
  Si el planificador o el subsistema de memoria del kernel asigna esas páginas a procesos en espacio de usuario o buffers del kernel, la DMA sobrescribirá datos del sistema operativo provocando inestabilidad o un kernel panic.
- **Resolución:**
  Tal como propone la sección 5 de la guía, se suministra el nodo formal `reserved-memory` en `system-user.dtsi` con la directiva `no-map` para asegurar que el kernel excluya `0x1C000000 - 0x1C100000` de su asignación dinámica.

---

### 6. Verificación con GHDL vs Vivado: unión (binding) de componentes del template IP
- **Descripción:** El template de IP de Vivado instancia el submódulo (`RegisterControl_leds_v1_0_S00_AXI_inst`) mediante una declaración `component` + instanciación, contando con la *default binding* del simulador. GHDL 6.0.0 no une estos componentes implícitamente con `--std=93` (warning `-Wbinding`, salidas `mode`/`val` indefinidas → fallo de asserts en `tb_axi_lite`).
- **Análisis:** VHDL permite la unión por nombre del componente con la entidad del mismo nombre en la misma biblioteca; GHDL la aplica, en cambio, en modo `--std=08` (verificado: los 5 testbenches pasan con `--std=08`, incluido `tb_axi_lite`). El código fuente es idéntico y sigue en estilo VHDL-93 (solo `std_logic_1164` y `numeric_std`), válido para Vivado sin cambios.
- **Resolución:** Simulaciones ejecutadas con `ghdl --std=08`. Se documenta en `docs/ESTADO.md` (nota metodológica). No es un error del código; es una diferencia de comportamiento del simulador frente al de Vivado.

---

### 7. Pines del XDC verificados contra el XDC maestro oficial (Arty Z7-20)
- **Descripción:** Las asignaciones de pines (sysclk H16, sw[0..1] M20/M19, led[0..3] R14/P14/N16/M14, btn D19/D20/L20/L19, tick L15) provienen originalmente del archivo del docente ("general .xdc for the PYNQ-Z1 board Rev. C").
- **Análisis:** En la migración se contrastaron **todos** contra el XDC oficial de Digilent para la Arty Z7-20 (`Digilent/digilent-xdc` → `Arty-Z7-20-Master.xdc`, Rev.B): coinciden pin a pin. También se verificó la parte (`xc7z020clg400-1`) y la DDR3 (`MT41J256M16 RE-125`) en el board file `digilentinc.com:arty-z7-20:part0:1.1` (el script usa el comodín `part0:*`), archivo `new/board_files/arty-z7-20/A.0/board.xml`.
- **Resolución:** Pines **verificados documentalmente** (nivel EJECUTADO para la comprobación contra el XDC oficial). Queda pendiente la validación eléctrica en placa (**REQUIERE HARDWARE**). Ver hallazgo #14.

---

### 8. Toolchains y utilidades ausentes en este equipo (estado real)
- `arm-linux-gnueabihf-gcc`: **no empaquetado** en esta Fedora 45. `gcc-arm-linux-gnu` existe pero los repos **no contienen glibc para el target** (`dnf search glibc-arm` → sin resultados) → la compilación cruzada POSIX para ARM no es viable aquí.
- `arm-none-eabi-gcc` (15.2.0): presente y **funcional** con newlib 4.5.0 extraída localmente desde el RPM oficial (`dnf download arm-none-eabi-newlib` + `rpm2cpio` en /tmp; sin sudo con contraseña en la sesión). Los programas baremetal y FreeRTOS compilan `-O2 -Wall -Wextra` con 0 avisos (`-isystem …/arm-none-eabi/include` + stubs). Instalación permanente: `sudo dnf install arm-none-eabi-newlib`.
- `shellcheck`: **ejecutado v0.11.0** extraído localmente del RPM oficial; **0 hallazgos** en los 6 scripts de `petalinux/scripts/`. Instalación permanente: `sudo dnf install ShellCheck`.
- `yosys` con plugin `ghdl` (`ghdl.so`): **ausente**; no existe paquete en los repos Fedora usados (`dnf search ghdl` / `dnf search yosys`) → chequeo opcional de sintetizabilidad **no realizado** (etiquetado como omitido en `docs/ESTADO.md`).

---

### 9. Confusión modelo vs IP real en la simulación de integración
- **Descripción:** `axis_broadcaster_0` y los `fifo_generator` son IPs de Xilinx; en simulación se sustituyen por modelos de comportamiento (`vivado/tb/axis_broadcaster_model.vhd`, `vivado/tb/fifo_behavioral_model.vhd`).
- **Análisis:** El testbench de integración valida la arquitectura y el reparto de datos (broadcaster, backpressure, conteo 16/16), pero **no** reproduce latencia ni semántica exacta de las IPs de Xilinx (p.ej. timings del FIFO `almost_full`, créditos del broadcaster) ni la DMA.
- **Resolución:** Etiquetar la simulación de integración como **"modelo, no IP de Xilinx"** (cumplido en los informes y en `docs/ESTADO.md`). La validación final requiere Vivado + placa.

---

### 10. Construcción del Block Design exige Vivado real (Vivado headless OK)
- **Descripción:** La creación del BD vía `build_bd.tcl` nunca se había ejecutado; la fidelidad se comprobaba solo con el verificador estático.
- **Análisis:** Al ejecutarlo en Vivado 2022.2 (Linux) apareció un bug Tcl latente: `puts "==> [ETAPA 3] ..."` — los corchetes se interpretan como sustitución de comando (`invalid command name "ETAPA"`).
- **Resolución:** `generate_bd_tcl.py` corregido (mensajes sin corchetes) y la construcción completa (BD → wrapper → bitstream → `.xsa`) ejecutada en VM. Ver `docs/ESTADO.md`.

---

### 11. `sd_prepare.sh` verificado solo sintácticamente (por seguridad)
- **Descripción:** Contiene `parted`, `mkfs.vfat`, `mkfs.ext4`, `mount`/`umount` sobre un dispositivo de bloque.
- **Análisis:** Ejecutarlo sobre el dispositivo equivocado destruiría datos del sistema. Las instrucciones prohiben ejecutar `dd`/`mkfs`/`parted` sobre dispositivos de bloque.
- **Resolución:** Script entregado **solo como generado** (`bash -n` OK); su ejecución exige que el estudiante indique explícitamente el dispositivo SD correcto y asuma los riesgos. Advertido en la cabecera del script y en el checklist (`docs/CHECKLIST_ESTUDIANTE.md`, Fase 5-6).

---

### 12. Board files de la PYNQ-Z1 inexistentes en Vivado 2022.2; PS7 configurado explícitamente (histórico)
- **Descripción:** El flujo de la guía asume `apply_bd_automation ... apply_board_preset`, es decir, board files de Digilent/PYNQ-Z1 instalados.
- **Análisis:** En Vivado 2022.2 integrado no aparecen los board files de la PYNQ-Z1 ni vía catálogo (`xhub`, `get_board_parts`), ni vía repo Digilent/vivado-boards (no incluye pynq-z1), ni vía websearch (bloqueado 402/404). Se confirmó que los equivalentes Vivado 2022.2 son solo plataformas Xilinx (VCU/KCU/…), sin pynq-z1.
- **Resolución:** La configuración completa del PS7 (DDR3, 16 bits, 525 MHz, MT41J256M16, banco 3/fila 15/col 10, UART0 115200 en MIO 14/15, SD0 + CD, QSPI, FCLK0=100 MHz, GP0) se reconstruye desde el `system.xsa` incluido en `PYNQ.../PetaLinuxFiles/pynq_z1.bsp` (configuración del docente para PYNQ-Z1, con la portabilidad exacta de Vivado/Vitis 2022.2 y la guía). Las propiedades validan contra el IP correctmente (orden: `PCW_PRESET_*` → `PCW_MIO_*` → resto, evitando el conflicto USB/QSPI/ENET compartido). El build de prueba confirmó `validate_bd_design` correcto.

---

### 13. Migración PYNQ-Z1 → PYNQ-Z2: equivalencia de pines verificada
- **Descripción:** El laboratorio se ejecutó y testeó originalmente en PYNQ-Z1; ahora se dispone de una placa PYNQ-Z2. El SoC es el mismo (xc7z020clg400-1, Zynq-7000) y los pines usados en el laboratorio son idénticos en ambas placas.
- **Análisis:** Se contrastaron los pines del `pynq_c.xdc` (template del docente, PYNQ-Z1 Rev. C) contra el XDC oficial de la PYNQ-Z2 (`Xilinx/PYNQ` v2.7.0, `boards/Pynq-Z2/base/vivado/constraints/base.xdc`):
  - `sw[0..1]` M20/M19 → idénticos
  - `btn[0..3]` D19/D20/L20/L19 → idénticos
  - `led[0..3]` R14/P14/N16/M14 → idénticos
  - `tick` (rgbleds_6bits[0]) L15 → idéntico
  - FPGA `xc7z020clg400-1` → idéntico
  - DDR3 `MT41J256M16 RE-125` → idéntico (la configuración PS7 del `pynq_z1.bsp` es válida para PYNQ-Z2)
  - `sysclk` H16: **PENDIENTE DE VERIFICAR** contra el board preset del PS7 en Vivado (no figura en el `base.xdc` de la Z2 porque el overlay base toma el reloj del PS FCLK; igual que en Z1, se deja marcado como "pines sin verificar" hasta disponer de Vivado + placa).
- **Resolución:** No fue necesario tocar RTL ni el Block Design. Se actualizaron encabezados XDC, `board_part` en `bd_spec.json` y `build_bd.tcl`, y los scripts PetaLinux/overlay al target PYNQ-Z2. El PS7 reconstruido desde el BSP del docente es directamente portable. `verify_bd.py` pasó 150/150 en esa etapa; tras la migración a Arty Z7-20 pasa **157/157** (EJECUTADO). **Este hallazgo es histórico**: el target actual es la Arty Z7-20 (ver #14).

---

### 14. Migración PYNQ-Z2 → Arty Z7-20: misma parte, mismos pines
- **Descripción:** El nuevo target es la **Digilent Arty Z7-20**. Se quería saber si el diseño (RTL, IP, BD, apps) seguía siendo válido sin cambios.
- **Análisis:** La Arty Z7-20 usa exactamente el mismo SoC (`xc7z020clg400-1`) y la misma DDR3 (`MT41J256M16 RE-125`, 16 bits, 525 MHz) que la PYNQ-Z2. Se contrastaron los pines del laboratorio contra `Digilent/digilent-xdc` → `Arty-Z7-20-Master.xdc` (Rev.B): sysclk H16, sw M20/M19, btn D19/D20/L20/L19, led R14/P14/N16/M14 y tick L15 son **idénticos**. El board file de Digilent (`digilentinc.com:arty-z7-20:part0:1.1`, con el comodín `part0:*` en los scripts) confirma parte y memoria.
- **Resolución:** No se modificó ni el RTL ni la arquitectura del BD. Se cambiaron target/board_part, nombres de XDC, flujo PetaLinux, overlays y documentación. `verify_bd.py` incluye ahora una sección 0 de identidad de placa y pasa **157/157** (EJECUTADO). La síntesis/bitstream/XSA para Arty queda **SOLO GENERADO** hasta reejecutar Vivado.

---

### 15. No existe BSP de Arty Z7-20 para PetaLinux 2022.2
- **Descripción:** El flujo original creaba el proyecto PetaLinux desde un `.bsp` (`pynq_z1.bsp`) que contenía la configuración del PS7.
- **Análisis:** Digilent publica `Digilent/Petalinux-Arty-Z7-20`, pero sus tags son **v2017.4** (y anteriores); no es compatible con PetaLinux 2022.2. La guía usa la versión 2022.2.
- **Resolución:** Se cambió el flujo a **XSA**: `petalinux-create -t project --template zynq -n arty_z7_20` + `petalinux-config --get-hw-description=<dir_del_xsa>`. El XSA lo exporta Vivado con el bitstream y la configuración completa del PS7. `create_project.sh` conserva la ruta BSP como alternativa si el estudiante consigue uno compatible.

---

### 16. El preset de la Arty Z7-20 desplaza la base de DDR
- **Descripción:** El `preset.xml` del board file de la Arty Z7-20 define `CONFIG.PCW_DDR_RAM_BASEADDR = 0x00100000` y `HIGHADDR = 0x1FFFFFFF` (511 MB), mientras que el laboratorio y el device tree asumen `0x00000000–0x1FFFFFFF` (512 MB).
- **Análisis:** Aplicar el preset de la placa sin más cambiaría el mapa de memoria respecto al que esperan las apps, el `reserved-memory` (`0x1C000000–0x1C100000`) y el kernel. No es una limitación eléctrica: la DDR de la Arty Z7-20 empieza en `0x00000000`.
- **Resolución:** `bd_spec.json` fija explícitamente `PCW_DDR_RAM_BASEADDR=0x00000000` y `PCW_DDR_RAM_HIGHADDR=0x1FFFFFFF`, de modo que el resultado no depende de si los board files están instalados. Si en el futuro se usa el preset sin estas propiedades, hay que revisar el device tree y las direcciones de los buffers.

---

### 17. LEDs LD2/LD3 "no encienden": el diseño está verificado correcto (diagnóstico)
- **Descripción:** Tras ejecutar la app en la Arty Z7-20, los LEDs verdes LD0/LD1 responden al programa pero LD2/LD3 aparentemente no. Hipótesis inicial: error de `PACKAGE_PIN` en el XDC para `led[2]`/`led[3]`.
- **Análisis (EJECUTADO, Vivado 2022.2 en la VM sobre `hardware_wrapper_routed.dcp`):**
  1. El XDC del repo coincide **exactamente** con `Arty-Z7-20-Master.xdc` oficial de Digilent: `led[0]=R14, led[1]=P14, led[2]=N16, led[3]=M14` (misma equivalencia que la PYNQ-Z2, ver hallazgo 14). No hay error de pines.
  2. En el diseño **routed** los 4 puertos tienen el `PACKAGE_PIN` correcto (`led[3]=M14` bank 35, `led[2]=N16` bank 35, `led[1]=P14` bank 34, `led[0]=R14` bank 34).
  3. Los 4 bits de `led_reg` del `fsm_controller` existen y están conectados a sus OBUF: `led[0]` ← `led_reg_reg[0]/Q`, `led[1]` ← réplica de fanout `led_reg_reg[1]_lopt_replica/Q`, `led[2]` ← `led_reg_reg[2]_lopt_replica/Q`, `led[3]` ← `led_reg_reg[3]/Q`.
  4. El RTL (`fsm_controller.vhd`), el IP (`RegisterControl_leds`: `mode[2:0]`, `val[3:0]`) y el BD (`create_bd_port led [3:0]`) usan 4 bits.
  5. `LED4_B` (L15, azul) parpadeando era el `tick_generator` **por diseño** en el bitstream de esa prueba; `LED5` no estaba conectado. Con el control RGB añadido después, `LED4`/`LED5` pasan a ser salidas de `rgb_led_controller` y el `tick` solo alimenta al `fsm_controller`.
- **Resolución:** No hay nada que corregir en Vivado/Vitis: el bitstream es correcto. La verificación en placa pendiente es funcional (modo VALUE con `val=15` debe encender los 4 LEDs; modo RIGHT/LEFT debe recorrer los 4). Si con `val=15` LD2/LD3 siguen apagados, la causa sería física (placa), no de diseño. Nota: durante el test DMA los patrones en LED son `6,0,8,2` (cada 250 ms), donde LD2 solo se enciende en la fase `6` y LD3 en la fase `8`; una observación rápida puede dar la impresión de que "no funcionan".

---

### 18. El multiplicador del periodo RGB no cumplía timing a 100 MHz
- **Descripción:** La primera implementación con `rgb_led_controller` cerró con **WNS = -0.440 ns** (TNS -10.955), aunque el resto del diseño ya cumplía. El camino crítico iba de `slv_reg2[8]` (registro AXI del semiperiodo) al enable/reset del contador de 32 bits, pasando por la multiplicación `CLK_PER_MS * period_ms` y la comparación `counter >= period_cycles - 1` en el mismo ciclo.
- **Análisis (EJECUTADO, Vivado 2022.2, `hardware_wrapper_timing_summary_routed.rpt`):** 10 niveles lógicos (4 CARRY4 + 1 DSP48E1 + LUTs) y 9.799 ns de retardo de datos para un requisito de 10 ns. El DSP de la multiplicación y el restador/comparador de 32 bits quedaban encadenados de forma combinacional.
- **Resolución:** Se registran `period_cycles` y `period_limit` (`period_limit = period_cycles - 1`) en un proceso síncrono. La multiplicación queda en un camino corto registro→DSP→registro y el contador solo compara contra un límite ya registrado. Resultado de la nueva implementación: **WNS +2.383 ns, TNS 0.000, WHS +0.041, 0 endpoints incumplidos**. El testbench `tb_rgb_led_controller` sigue pasando (incluye cambio de periodo, `period_ms=0` y saturación).

---

### 19. `package_ip.tcl` y `etapa1.tcl` tenían el mismo bug de corchetes Tcl
- **Descripción:** Al ejecutar por primera vez `vivado/scripts/package_ip.tcl` en la VM (Vivado 2022.2) falló con `invalid command name "ETAPA"`. Los mensajes `puts "==> [ETAPA 2] ..."` usan corchetes, que Tcl interpreta como sustitución de comando. Es el mismo defecto que ya se había corregido en `build_bd.tcl` (hallazgo 10), pero quedaba en los otros dos scripts.
- **Análisis (EJECUTADO):** El fallo aparecía en la línea 13 de `package_ip.tcl` antes de crear nada; `etapa1.tcl` tenía el mismo patrón en 9 mensajes y habría fallado igual. No afecta al RTL, solo a la automatización.
- **Resolución:** Se cambiaron todos los `puts "==> [ETAPA N] ..."` por `puts "==> ETAPA N: ..."` en `package_ip.tcl` y `etapa1.tcl`. Tras la corrección, el empaquetado del IP terminó con `EXIT=0` y el proyecto `xilinx.com:user:RegisterControl_leds:1.0` quedó registrado con los puertos `mode`, `val`, `rgb_period`, `rgb_color` y `rgb_enable`.

---

### 20. `assign_bd_address` colocaba el IP de usuario en `0x40000000` (crítico para la placa)
- **Descripción:** La guía exige `RegisterControl_leds` en `0x43C00000`, y las apps bare-metal/FreeRTOS y `fpga_ctl.c` escriben en `0x43C00000`. Sin embargo, el Block Design generado por `build_bd.tcl` asignó el IP de usuario en **`0x40000000`**.
- **Análisis (EJECUTADO):** Se leyó el mapa real del XSA: en `hardware.hwh` el bloque `RegisterControl_leds_0` aparece con `C_BASEADDR = 0x40000000` y rango 4 K, y el `xparameters.h` del BSP confirma las dos DMA en `0x40400000` / `0x40410000` pero no expone el IP de usuario en `0x43C00000`. La causa es que `assign_bd_address` asigna automáticamente y coloca el periférico de menor rango (4 K) en el primer hueco libre a partir de `0x40000000`; el comentario del script asumía un rango de 64 K y que el asignador respetaría `0x43C00000`, lo que no ocurre. `verify_bd.py` no lo detectaba porque solo comprobaba la presencia de `assign_bd_address`, no las direcciones resultantes. En hardware, cualquier acceso a `MODE`/`VALUE` habría escrito en el sitio equivocado y el laboratorio no funcionaría (los LEDs no responderían), aunque la simulación y la compilación pasaran.
- **Resolución:** Tras `assign_bd_address` el script fuerza el mapa con un procedimiento `force_seg_addr` (sobre los nombres de segmento del PS: `set_property offset`/`range 64K`) para `RegisterControl_leds_0 = 0x43C00000`, `axi_dma_reception = 0x40400000` y `axi_dma_transmission = 0x40410000`, y aborta con `error` si el offset no queda como se pide. (El primer intento filtrando por celda tocaba también los segmentos DDR de las DMA y falló con `proposed address '0x4040_0000 [ 512M ]' is misaligned`; por eso se usan los nombres de segmento.) Se añadieron 3 comprobaciones a `verify_bd.py` (ahora **182/182**) para que el verificador exija los tres offsets explícitos. Hay que regenerar bitstream y XSA, y recrear la plataforma de Vitis, porque el decodificador de direcciones del interconnect forma parte del hardware.

---

### 21. La guía dice que el Heartbeat está en la opción 5; la app implementada lo muestra en la 8
- **Descripción:** `guia_estudiante.txt` e `instrucfciones.md` piden que la opción 5 del menú FreeRTOS muestre el contador `Heartbeat`. En `vitis/freertos/main_freertos.c` el menú se amplió a 0-8 (opciones 5-7 para el control RGB) y el estado del sistema —con el Heartbeat— quedó en **`8 - System status`**.
- **Análisis (EJECUTADO):** El código compila y la captura del listado de la guía (`docs/guia_completa.md`, bloque de `main_freertos.c`) muestra el menú original 0-5 con `5 - System status`; la versión del repositorio añade RGB y desplaza el estado a la opción 8. La tarea `heartbeat` incrementa un contador cada 500 ms (`vTaskDelay(ms_to_ticks(500))`, prioridad 1) y `case '8'` imprime `Heartbeat : %u` junto al modo actual y el heap libre. No es un fallo funcional: es una ampliación de menú.
- **Resolución (decidida con el estudiante):** se mantiene el código tal cual (no se renumera para no romper el control RGB ya probado) y la captura se hará con la **opción 8**, mostrando el contador subir entre pulsaciones. Se actualizó el texto de `docs/guia_completa.md` y `docs/PLAN_CAPTURAS.md` para reflejar la opción 8 y se deja constancia aquí de la diferencia con la guía original. La captura sigue siendo **REQUIERE HARDWARE**.
