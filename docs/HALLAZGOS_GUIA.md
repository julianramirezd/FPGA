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
  En `pynq_c.xdc`, los puertos de entrada manual (`sw`, `btn`, `sysclk`) vienen comentados por defecto en el archivo base del docente.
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
