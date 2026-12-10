# Plan de capturas para `guia_completa.md`

Este documento mapea cada marcador `[PENDIENTE-ESTUDIANTE: ...]` de
`guia_completa.md` con el procedimiento concreto para capturarlo. Al completar
cada item, reemplazar el marcador en la guia por la ruta de la imagen
(`docs/img/<nombre>.png` o `docs/img/<nombre>.jpg`) y marcar aqui.

Convencion: las imagenes van en `docs/img/`. Capturas de pantalla: PNG.
Fotos de la placa: JPG (telefono, con buena luz y enfoque a la zona de LEDs/switches).

---

## A. Capturas en la placa / terminal UART (hoy mismo, con la placa conectada)

Terminal: `picocom -b 115200 /dev/ttyUSB0` (o el que enumere el FTDI) o la
ventana del emulador de terminal usada. Captura con la herramienta del propio
terminal (captura de pantalla) o seleccionando el texto y tomando captura.

> Sin placa (`0403:6010` no aparece) ni imagen de PetaLinux, A1/A3/A4/A6 no se
> pueden ejecutar. Hay imágenes **simuladas** del formato esperado en
> `docs/img/capturas_simuladas/` — ver `docs/CAPTURAS_SIN_PLACA.md`. No son
> evidencia y no deben ir al informe como resultado.

- [ ] **A1 — Arranque hasta login** (marcador en "Fase 6 — Tarjeta SD y arranque"):
  reiniciar la placa (jumper SD) y capturar la ventana con FSBL/U-Boot/kernel
  hasta `arty_z7_20 login:` y el login de `petalinux`. Una sola captura de la
  ventana completa sirve. → `docs/img/arranque_uart.png`
- [ ] **A2 — Menu + opciones 1/2/3** (`./fsm_demo_arm`):
  capturar el menu y ejecutar opcion 1 (drift right), 2 (drift left) y 3
  (Value, p. ej. `15`). **Foto de la placa en paralelo** mientras corren (ver C2).
  → `docs/img/uart_menu_leds.png`
- [ ] **A3 — DMA 16/16** (opcion 4 con datos 1,2,3,4 repetidos):
  captura de la salida completa con
  `DMA TEST PASSED: 16/16 data values correct`. → `docs/img/uart_dma_16.png`
  (sirve para los dos marcadores de DMA bajo Linux).
- [ ] **A4 — devmem antes/después** (marcador de `fpga_manager`/MODE):
  ```bash
  sudo devmem 0x43C00000        # lee MODE (0 = IDLE)
  sudo devmem 0x43C00000 32 1   # RIGHT: los LEDs corren
  sudo devmem 0x43C00000 32 0   # vuelve a IDLE
  ```
  Capturar terminal con las tres salidas. → `docs/img/devmem_mode.png`
- [x] **A5 — hexdump 66 55 99 aa** (bit2bin sobre un .bit real) — **EJECUTADO**:
  es un paso de PC, no de placa. Se ejecutó en la VM sobre el bitstream real
  (`bit2bin.py hardware_wrapper.bit mi_diseno.bin`, 4 045 564 B) y `hexdump`
  muestra `66 55 99 aa` en `0x30`.
  → `docs/img/capturas/hexdump_mi_diseno.png`
- [ ] **A6 — (opcional) fpga_manager `state=operating`**:
  requiere `.bin` + `.dtbo` del overlay (`load_overlay.sh`). Si se prueba con
  el `.bin` de A5, capturar `cat /sys/class/fpga_manager/fpga0/state`.
  Si no se prueba, dejar el marcador como SOLO GENERADO en la guia con nota.

## B. Capturas en Vivado (VM, sin recompilar: solo abrir el proyecto)

VM: `~/ArtyZ7/Proyecto/vivado/build_hardware/lab_fsm_hardware.xpr`.
Abrir el BD (`Sources → hardware.bd` doble clic). Captura de pantalla con la
ventana de Vivado completa (para que se vea el proyecto abierto).

- [ ] **B1 — Wizard de creacion de proyecto** (marcador "ventana de creacion
  del proyecto"): `File → New Project...` avanzar hasta la pagina de
  seleccion de parte y capturar con `xc7z020clg400-1` resaltado; luego
  Cancelar (no hace falta terminar el wizard). → `docs/img/vivado_wizard.png`
- [ ] **B2 — Block Design completo** (marcador "diagrama de bloques completo"):
  vista del BD completo, Zoom to Fit (`Ctrl+Shift+F` para encuadrar; en Vivado
  es el boton "Zoom Fit"). → `docs/img/bd_completo.png`
- [ ] **B3 — Jerarquia DataStreamDMA expandida** (si aplica al diseño: jerarquia
  de fuentes en `Sources`, expandir el BD). → `docs/img/bd_jerarquia.png`
- [ ] **B4 — Validate Design** (marcador "Validate Design sin errores"):
  pulsar el boton de validar (F6 en el BD) y capturar la consola Tcl con
  `validate_bd_design` y `INFO: validate_bd_design: OK`. → `docs/img/bd_validate.png`
- [ ] **B5 — Config DMA recepcion (MM2S)**: doble clic en el bloque DMA de
  recepcion; capturar la pagina donde se ve el canal **M AXIS MM2S habilitado**
  (y S2MM no). → `docs/img/dma_mm2s_cfg.png`
- [ ] **B6 — Config DMA transmision (S2MM)**: doble clic en el DMA de
  transmision; capturar con el canal **S AXIS S2MM habilitado**. →
  `docs/img/dma_s2mm_cfg.png`
- [ ] **B7 — Config FIFO AXI4-Stream**: doble clic en cada FIFO
  (`fifo_generator_0` y `fifo_generator_1`); capturar las paginas de Native
  AXI4-Stream / profundidad. → `docs/img/fifo_cfg.png`
- [ ] **B8 — Config Broadcaster**: doble clic en `axis_broadcaster_0`; capturar
  numero de puertos (2) y canal maestro. → `docs/img/broadcaster_cfg.png`
- [ ] **B9 — Address Editor con las 3 direcciones base** (marcador "Address
  Editor"): pestaña `Address Editor` con DMA MM2S, DMA S2MM y
  RegisterControl_leds en `0x43C00000`. → `docs/img/address_editor.png`
- [ ] **B10 — check_syntax sin errores** (marcador de Etapa 1): en el proyecto
  (o en un proyecto nuevo rapido con los VHDL de Etapa 1: `top_leds.vhd`,
  `tick_generator.vhd`, `fsm_controller.vhd`), ejecutar `check_syntax` en la
  consola Tcl y capturar el mensaje `INFO: [Vivado 12-*] ... checking module
  top_leds` sin errores. → `docs/img/check_syntax.png`

### B11 — IP RegisterControl_leds (3 capturas de la Etapa 2)

Abrir el proyecto/ip_repo en Vivado:
- [ ] **B11a — Review and Package** (marcador "pestana Review and Package del
  IP Packager"): `Tools → Create and Package New IP... → Package your current
  project` y avanzar hasta la pestana `Review and Package`; capturar y
  Cancelar sin empaquetar de nuevo. → `docs/img/ip_packager_review.png`
- [ ] **B11b — Repositorio IP en Settings** (marcador "repositorio IP añadido"):
  `Settings → IP → Repository` con `+ <repo>/vivado/ip_repo` listado. →
  `docs/img/ip_repo_settings.png`
- [ ] **B11c — IP en el Catalogo** (marcador "RegisterControl_leds visible en
  el IP Catalog"): en el IP Catalog, seccion `User Repository`, capturar la
  entrada `RegisterControl_leds v1.0`. → `docs/img/ip_catalog.png`

## C. Capturas en Vitis (VM)

- [ ] **C1 — Plataforma compilada** (marcador "plataforma compilada en Vitis"):
  abrir Vitis 2022.2 con el workspace del lab
  (`~/ArtyZ7/Proyecto/vitis`), seleccionar `hardware_platform` en el Explorer
  y capturar la vista con la plataforma y sus dominios
  (standalone/freertos) sin errores. → `docs/img/vitis_platform.png`

## D. Fotos de la placa (camara del telefono)

- [ ] **D1 — LEDs de Etapa 1 con switches** (marcador "Foto — LEDs de la placa
  con cada combinacion de switches"): requiere el bitstream de Etapa 1
  (`top_leds`) programado por JTAG (Hardware Manager → Program Device, con USB
  pasado a la VM). Fotos de la placa con sw=00 (LED fijo), sw=01/10 (LED
  corriendo; puede ser una foto con exposicion larga o dos frames), sw=11 (LEDs
  copian botones). → `docs/img/etapa1_leds_00.jpg`, `_01.jpg`, `_11.jpg`
- [ ] **D2 — LEDs de las opciones 1/2/3 de la app Linux** (complementa A2):
  foto de la placa con los 4 LEDs visibles durante drift right y con Value=15
  (los 4 encendidos). → `docs/img/app_leds_drift.jpg`, `app_leds_valor15.jpg`
- [ ] **D3 — Foto del arranque** (opcional, complementa A1): placa encendida
  con DONE encendido y jumpers en SD visibles. → `docs/img/placa_arranque.jpg`

## E. Pendientes que requieren construccion (no solo captura)

- [x] **Compilacion de fsm_demo** (2 marcadores) — **EJECUTADO por
  cross-compilacion en la VM**: opción 1 aplicada. El rootfs de PetaLinux no
  trae gcc; se compiló con `arm-linux-gnueabihf-gcc -O2 -Wall main.c
  fpga_ctl.c -o fsm_demo` del toolchain de Vitis 2022.2, con **0 warnings**, y
  `file` confirma `ELF 32-bit LSB, ARM, EABI5`.
  → `docs/img/capturas/compilacion_fsm_demo_cross.png` (ver `docs/CAPTURAS_SIN_PLACA.md`).
- [ ] **Opcion 8 Heartbeat (FreeRTOS)**: el menu implementado (0-8) muestra el
  estado del sistema, con el contador Heartbeat, en la opcion 8; la guia
  original decia opcion 5 (ver HALLAZGOS #21). Requiere cargar
  `main_freertos.elf` por JTAG (XSCT/Vitis debugger en la VM con USB pasado).
  Capturar la salida del contador si se ejecuta; si no, dejar el marcador como
  REQUIERE HARDWARE.
