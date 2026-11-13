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
  En Vivado Tcl, `check_syntax` requiere especificar los archivos como argumento (ej. `check_syntax [get_files *.vhd]`), o bien ejecutar la verificación con `synth_design -lint` o el parser VHDL integrado.
- **Resolución:**
  En el script automatizado `vivado/scripts/etapa1.tcl`, se incluye `check_syntax [get_files *.vhd]` y se añade además verificación completa mediante síntesis fuera de contexto (`synth_design -top top_leds -part xc7z020clg400-1`).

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
