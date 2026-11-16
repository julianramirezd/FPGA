# Migración del laboratorio a Digilent Arty Z7-20

Este documento responde a dos preguntas:

1. **Qué hace falta** para construir y ejecutar el laboratorio en una Arty Z7-20.
2. **Para qué sirve cada parte** del repositorio.

> **Alcance de la migración.** El diseño se concibió para PYNQ-Z1/PYNQ-Z2. La
> Arty Z7-20 usa el **mismo SoC** (`xc7z020clg400-1`), la **misma DDR3**
> (`MT41J256M16 RE-125`, 512 MB) y **los mismos pines** para reloj, switches,
> pulsadores, LEDs y el LED de `tick`. Por eso **no se modificó el RTL ni la
> arquitectura del Block Design**: solo el target de placa, los nombres de
> archivos/scripts y el flujo de PetaLinux (BSP → XSA).

## 1. Estado de verificación (13-11-2026)

| Comprobación | Nivel | Resultado |
|---|---|---|
| `python3 vivado/scripts/verify_bd.py` | **EJECUTADO** | **179/179 PASS**, 0 errores |
| Testbenches GHDL (`tb_tick_generator`, `tb_fsm_controller`, `tb_stream_transform`, `tb_axi_lite`, `tb_integration`, `tb_rgb_led_controller`) | **EJECUTADO** | 6/6 PASS con `--std=08` |
| `python3 petalinux/tests/test_bit2bin.py` | **EJECUTADO** | Suite completa PASS |
| Compilación host de la app Linux (`gcc -O2 -Wall -Wextra`) | **EJECUTADO** | 0 warnings |
| `dtc -@` de `mi_diseno.dts` y `test_reserved_memory.dts` | **EJECUTADO** | `.dtbo` / `.dtb` regenerados |
| `bash -n` + `shellcheck` de `petalinux/scripts/*.sh` | **EJECUTADO** | 0 hallazgos |
| **Vivado 2022.2 completo** (`build_bd.tcl`: BD + `validate_bd_design` + síntesis + implementación + bitstream + XSA) | **EJECUTADO** | **OK**. `validate_bd_design` sin errores; `write_bitstream completed successfully`; **WNS 2.383 ns, TNS 0.000, WHS 0.041, 0 endpoints incumplidos** (9426 endpoints); 5367/5367 nets enrutadas, 0 errores de ruteo. Utilización: 2457 LUT (4.62 %), 3493 FF (3.28 %), 4 BRAM (2.86 %), 1 DSP. `hardware_wrapper.xsa` 438 KB, `.bit` 3.9 MB |
| **XSA exportado (`hardware.hwh`)** | **EJECUTADO** | `PCW_EN_SDIO0=1`, `PCW_SD0_PERIPHERAL_ENABLE=1`, `PCW_SD0_SD0_IO=MIO 40 .. 45`, `PCW_EN_QSPI=1`, DDR `0x00000000–0x1FFFFFFF` |
| **Vitis 2022.2** (`create_platform.tcl` + `build_apps.tcl`) sobre ese XSA | **EJECUTADO** | Plataforma `hardware_platform` + `fsbl.elf`; `main_baremetal.elf` (250 408 B) y `main_freertos.elf` (503 696 B), 0 warnings de usuario; FreeRTOS tick 1000 Hz, heap 64 KB |
| PetaLinux (proyecto `arty_z7_20`, `BOOT.BIN`) | **EJECUTADO** | `create_project.sh ./hardware_wrapper.xsa arty_z7_20`: `petalinux-create -t project --template zynq` + `petalinux-config --get-hw-description` (XSA renombrado a `system.xsa`), `system-user.dtsi` instalado. `petalinux-build` → **4232/4232 tareas OK**; DTB con SD0 `okay`, QSPI, `reserved-memory/dma_buf@0x1c000000`. `package_boot.sh` → **`BOOT.BIN` 4.9 MB** (`Bootimage generated successfully`), regenerado con el XSA actualizado que incluye `rgb_led_controller`. Artefactos: `image.ub` 17 MB, `rootfs.tar.gz` 12 MB, `system.bit` 3.9 MB, `u-boot.bin` 945 KB, `zynq_fsbl.elf` 442 KB, `system.dtb` 20 KB. |
| Arranque por SD, UART, LEDs, DMA 16/16 | **EJECUTADO** | Arranque por SD verificado (DONE encendido, LEDs de Ethernet activos, UART por J14 a 115200 8N1). Prueba DMA 16/16 pasada: **DMA TEST PASSED: 16/16 data values correct**. |

> La ejecución de Vivado anterior a esta (la que figuraba en `docs/ESTADO.md`)
> correspondía al target PYNQ-Z2. **La fila de arriba sí es evidencia de la Arty
> Z7-20**: se obtuvo con `build_bd.tcl` regenerado desde `bd_spec.json`, board
> file `digilentinc.com:arty-z7-20:part0:1.1` resuelto con el comodín `part0:*`.
>
> Correcciones de spec que hicieron falta para que el XSA quedara correcto:
> los parámetros del PS7 eran `PCW_SDIO0_PERIPHERAL_ENABLE` /
> `PCW_SDIO0_SDIO0_IO` (no existen; los correctos son `PCW_EN_SDIO0` +
> `PCW_SD0_PERIPHERAL_ENABLE` / `PCW_SD0_SD0_IO`), la FIFO usaba `HAS_TLAST`
> (el parámetro real es `Enable_TLAST`) y el árbol MIO no marcaba `SD 0` ni
> `qspi0_*`. Sin esas correcciones **el bitstream se generaba igual**, pero el
> XSA salía sin SD ni QSPI y PetaLinux habría arrancado sin tarjeta SD.
>
> Advertencias conocidas y benignas: 12 `CRITICAL WARNING: [Netlist 29-160]`
> al aplicar el XDC que el propio PS7 genera (`drive`/`iostandard` sobre pines);
> 6 warnings DRC de IP de Xilinx (`PDCN-1569`, `RTSTAT-10`, `REQP-181`) y 2
> `WARNING: [BD 41-1629]` de segmentos esclavos excluidos del mapa de
> direcciones. **0 errores** en todos los casos.

## 2. Qué se necesita

### 2.1 Hardware

- Placa **Digilent Arty Z7-20** (Zynq-7020, `xc7z020clg400-1`).
- Cable **micro-USB de datos** en el conector marcado **`PROG UART`** (J14). Es
  un FT2232H (`0403:6010`) con dos canales:
  - **JTAG** para programar/Depurar desde Vivado/Vitis.
  - **UART** a **115200 8N1** (`/dev/ttyUSB1` en Linux suele ser el canal UART).
  - El otro conector micro-USB (`UART`, J13) es un FT232R (`0403:6001`) y **no**
    da JTAG; no sirve para programar la FPGA.
- **microSD** de 8 GB o más (se reparticiona: FAT32 512 MB + ext4). La placa
  **no** expone la SD por USB: para escribirla desde el PC usa un **lector de
  tarjetas USB**, o arranca Linux por JTAG y grábala desde la propia placa.
- Fuente de 5 V (el USB puede alimentarla, pero para uso estable se recomienda
  la fuente de barril de 5 V).
- **Jumper de boot mode** en posición **SD** para arrancar la imagen de PetaLinux.
  Para programar la FPGA por JTAG (Etapa 1 o depuración) puede dejarse en JTAG/QSPI,
  pero el arranque Linux del laboratorio es desde SD.
- Opcional: cable Ethernet (la imagen arranca sin red; la red solo sirve para
  `ssh`/transferencia de archivos).

### 2.2 Software

| Herramienta | Versión | Para qué |
|---|---|---|
| **Vivado ML** | 2022.2 | RTL, IP AXI-Lite, Block Design, bitstream y `.xsa` |
| **Vitis** | 2022.2 | Plataforma, aplicaciones bare-metal y FreeRTOS |
| **PetaLinux Tools** | 2022.2 | Kernel, rootfs, device tree, `BOOT.BIN` |
| **Board files de Arty Z7-20** | `digilentinc.com:arty-z7-20:part0:1.1` (el script usa el comodín `part0:*`) | Preset de placa (opcional pero recomendado) |
| Terminal serie | `picocom`, `minicom`, `screen` o equivalente | Consola de la placa a 115200 8N1 |
| Driver USB-JTAG/UART de Digilent | Adecuado al FTDI de la placa | `lsusb` debe mostrar `0403:6010` (FT2232H) |

Vivado/Vitis/PetaLinux **2022.2** es la versión de la guía. La instalación en una
VM Ubuntu 22.04 está descrita en [`INSTALACION_2022.2.md`](INSTALACION_2022.2.md).
No se necesita licencia de pago: el dispositivo `xc7z020` está cubierto por
Vivado ML Standard/WebPACK.

#### Instalar los board files (recomendado)

El repositorio oficial [`Digilent/vivado-boards`](https://github.com/Digilent/vivado-boards)
**sí incluye** la Arty Z7-20 (a diferencia de la PYNQ-Z2):

```bash
git clone --depth 1 https://github.com/Digilent/vivado-boards.git /tmp/vivado-boards
# Copiar la carpeta de la placa al catálogo de Vivado:
cp -r /tmp/vivado-boards/new/board_files/arty-z7-20 \
      "$(dirname "$(dirname "$(command -v vivado)")")/data/boards/board_files/"
```

La ruta exacta cambia según la instalación (`<Vivado>/data/boards/board_files/`).
Después, en la consola Tcl de Vivado:

```tcl
get_board_parts *arty-z7-20*
# Debe listar: digilentinc.com:arty-z7-20:part0:1.1 (la versión puede variar)
```

Los scripts aplican el `board_part` **solo si está instalado** (`get_board_parts
-quiet`); si no lo está, el diseño sigue funcionando porque el PS7 se configura
de forma explícita en `vivado/spec/bd_spec.json`.

## 3. Qué se migró y qué no

| Elemento | Cambio |
|---|---|
| `vivado/spec/bd_spec.json` | `board_part` → `digilentinc.com:arty-z7-20:part0:1.1` (el script usa el comodín `part0:*`); ventana DDR explícita `0x00000000–0x1FFFFFFF`; nombres de XDC/XSA y del proyecto |
| `vivado/constraints/pynq_c.xdc` | Renombrado a **`arty_z7_20_c.xdc`**; pines contrastados con `Arty-Z7-20-Master.xdc` |
| `vivado/constraints/pynq_bd.xdc` | Renombrado a **`arty_z7_20_bd.xdc`** |
| `vivado/scripts/*` | Target Arty, `board_part` opcional, verificación de identidad de placa |
| `vitis/scripts/create_platform.tcl` | Comentarios/target Arty; misma plataforma PS7/UART0 |
| `petalinux/scripts/*` | Flujo **XSA** (`petalinux-create -t project --template zynq` + `--get-hw-description`), proyecto `arty_z7_20` |
| `petalinux/overlay/*` | `model`/`compatible` → `digilent,arty-z7-20`, `xlnx,zynq-7000` |
| `vivado/src/*.vhd`, `vivado/tb/*.vhd` | **Sin cambios** (mismo SoC, mismos periféricos) |
| `vitis/baremetal`, `vitis/freertos` | **Sin cambios** (mapa de direcciones idéntico) |
| `petalinux/app/*` | **Sin cambios** (mismas direcciones físicas) |

### Diferencia importante del preset de la Arty

El board file de la Arty Z7-20 define el preset del PS7 con
`PCW_DDR_RAM_BASEADDR = 0x00100000` y `HIGHADDR = 0x1FFFFFFF` (511 MB). Este
proyecto fija explícitamente **`0x00000000–0x1FFFFFFF` (512 MB)** para que:

- el mapa de memoria coincida con el que esperan las apps, el `reserved-memory`
  (`0x1C000000–0x1C100000`) y el device tree;
- el resultado no dependa de si los board files están instalados.

Es una decisión de portabilidad, no un requisito eléctrico de la placa. El
rango `0x00000000–0x1FFFFFFF` es DDR válida en la Arty Z7-20.

## 4. Flujo completo paso a paso

Ejecutar desde la raíz del repositorio, con el entorno AMD cargado
(`source /opt/Xilinx/Vivado/2022.2/settings64.sh`, etc.).

### Fase 1 — Etapa 1: RTL puro (LEDs, switches, pulsadores)

```bash
vivado -mode batch -source vivado/scripts/etapa1.tcl
```

- Genera `vivado/build_etapa1/top_leds.bit`.
- Programar con **Hardware Manager** y probar `sw[1:0]` con los LEDs.
- Nivel: **SOLO GENERADO** en cuanto a Vivado; el RTL está verificado en GHDL.

### Fase 2 — Etapa 2/3: IP AXI-Lite + Block Design + DMA

```bash
# (re)generar el Tcl desde la especificación, si se edita bd_spec.json
python3 vivado/scripts/generate_bd_tcl.py
python3 vivado/scripts/verify_bd.py        # 179/179 (EJECUTADO)

vivado -mode batch -source vivado/scripts/build_bd.tcl
```

- Crea el BD completo: PS7 + `RegisterControl_leds` + AXI DMA (MM2S/S2MM) +
  FIFOs + broadcaster + `stream_transform` + `tick_generator`/`fsm_controller`.
- Valida, sintetiza, implementa, genera bitstream y exporta
  **`hardware_wrapper.xsa`**.
- Nivel: **SOLO GENERADO** hasta repetirlo con Vivado 2022.2.

### Fase 3 — Vitis: bare-metal y FreeRTOS

```bash
# Copiar el XSA a la raíz del repo (create_platform.tcl lo busca ahí)
cp ~/ProjectVM/hardware_wrapper.xsa .
xsct vitis/scripts/create_platform.tcl
```

- Crea `vitis/workspace/hardware_platform` con dominios `standalone` y
  `freertos10_xilinx` (tick 1000 Hz, heap de 64 KB, UART0).
- Crear en Vitis las aplicaciones `main_baremetal.c` y `main_freertos.c` sobre
  esa plataforma y compilarlas.
- Nivel: **SOLO GENERADO** para Arty; los fuentes ya compilaron antes con
  Vitis/xsct para el target anterior.

### Fase 4 — PetaLinux: imagen Linux desde el XSA

No hay BSP oficial de Arty Z7-20 para PetaLinux 2022.2: el repositorio
`Digilent/Petalinux-Arty-Z7-20` es de **2017.4** y no es compatible. Por eso el
flujo es **XSA + plantilla `zynq`**:

```bash
# 1) Crear el proyecto e importar el hardware
./petalinux/scripts/create_project.sh ./hardware_wrapper.xsa arty_z7_20
#    (WITH_DTSI=1 ./petalinux/scripts/create_project.sh ... para instalar
#     el reserved-memory de system-user.dtsi en el proyecto)

# 2) Compilar kernel + rootfs + device tree
./petalinux/scripts/build_project.sh arty_z7_20

# 3) Empaquetar BOOT.BIN (FSBL + bitstream + U-Boot)
./petalinux/scripts/package_boot.sh arty_z7_20
```

- Requiere `source /opt/petalinux/2022.2/settings.sh` (o
  `PETALINUX_SETTINGS=/ruta/settings.sh`). Los scripts usan
  `/home/julian/settings.sh` por defecto.
- El proyecto queda en `./arty_z7_20/` e incluye `images/linux/`.
- Nivel: **EJECUTADO** en la VM (PetaLinux 2022.2): proyecto `arty_z7_20`
  creado desde el XSA, build completo (4232 tareas) y `BOOT.BIN` 4.9 MB.
  Arranque en placa verificado (EJECUTADO): SD con jumper en SD, UART J14 a 115200 8N1.

### Fase 5 — Aplicación Linux (cross-compilación)

Con el toolchain del SDK de PetaLinux/Vitis:

```bash
arm-linux-gnueabihf-gcc -O2 -Wall -Wextra \
  -Ipetalinux/app petalinux/app/fpga_ctl.c petalinux/app/main.c \
  -o petalinux/app/fsm_demo_arm
```

> **No compiles para la placa con `-DSIMULATED_HARDWARE`.** Esa macro sustituye
> `/dev/mem` por memoria simulada y solo sirve para probar la lógica en el PC.
> Para ejecutar en la Arty Z7-20, compila **sin** esa macro.

**Estado: EJECUTADO en la VM** con el GCC 11.2.0 de Vitis
(`~/Xilinx/Vitis/2022.2/gnu/aarch32/lin/gcc-arm-linux-gnueabi/bin/arm-linux-gnueabihf-gcc`):
`fsm_demo_arm` es un ELF 32-bit ARM EABI5 de 17 868 B, enlazado dinámico contra
`ld-linux-armhf.so.3`, `-O2 -Wall -Wextra` **sin** `-DSIMULATED_HARDWARE`, 0
avisos. **Ejecutado en la Arty Z7-20** por consola UART (J14, 115200 8N1): prueba DMA 16/16 pasada — **DMA TEST PASSED: 16/16 data values correct**.

`sd_prepare.sh` copia `fsm_demo_arm` a `/home/root/` si existe. La app también
puede compilarse en la propia placa con `gcc` (el rootfs de PetaLinux no siempre
trae compilador; lo normal es cross-compilar).

### Fase 6 — Tarjeta SD y arranque

> **Precaución:** `sd_prepare.sh` ejecuta `parted`, `mkfs.vfat`, `mkfs.ext4` y
> `mount`. **Destruye el contenido del dispositivo que le indiques.** No lo
> ejecutes sobre el disco del sistema. Verifica dos veces el dispositivo con
> `lsblk` y desconecta otras unidades USB.

```bash
lsblk                              # identificar la microSD, p. ej. /dev/sdb
sudo bash petalinux/scripts/sd_prepare.sh /dev/sdX ./arty_z7_20
```

El script crea:

- `p1`: FAT32, 512 MB, etiqueta `BOOT` → `BOOT.BIN`, `image.ub`, `boot.scr`.
- `p2`: ext4, resto → `rootfs.tar.gz` extraído y, si existe, `fsm_demo_arm`.

Después:

1. Expulsar la SD (`sync`, `udisksctl unmount`).
2. Poner el **jumper de boot en SD**.
3. Conectar micro-USB (UART/JTAG) y alimentación.
4. Abrir la consola serie:

```bash
picocom -b 115200 /dev/ttyUSB1
```

Debe verse FSBL → U-Boot → kernel → login de PetaLinux. Nivel: **EJECUTADO** (verificado en Arty Z7-20 real: DONE encendido, LEDs de Ethernet activos, consola UART por J14 a 115200 8N1).

### Fase 7 — Cargar el overlay y ejecutar la app

```bash
# En la placa, como root:
python3 bit2bin.py mi_diseno.bit mi_diseno.bin   # o copiar el .bin ya generado
sudo bash petalinux/scripts/load_overlay.sh mi_diseno.bin mi_diseno.dtbo
cat /sys/class/fpga_manager/fpga0/state          # debe decir "operating"
sudo ./fsm_demo_arm
```

Comprobaciones rápidas:

```bash
sudo devmem 0x43C00000          # lee MODE
sudo devmem 0x43C00000 32 1     # LEDs en modo RIGHT
sudo devmem 0x43C00000 32 0     # vuelve a IDLE
```

Nivel: **EJECUTADO** (verificado en Arty Z7-20 real: `./fsm_demo_arm` ejecutado, prueba DMA 16/16 pasada — **DMA TEST PASSED: 16/16 data values correct**).

## 5. Para qué sirve cada parte del repositorio

### `vivado/` — hardware

| Ruta | Función |
|---|---|
| `src/tick_generator.vhd` | Genera el `tick` de ~4 Hz a partir del reloj de 100/125 MHz |
| `src/fsm_controller.vhd` | FSM de los modos IDLE/RIGHT/LEFT/VALUE/DMA y consumo AXI-Stream |
| `src/stream_transform.vhd` | Transforma el stream (impar +5, par −2, 32 bits) |
| `src/top_leds.vhd` | Top de la Etapa 1: switches/pulsadores → FSM → LEDs |
| `ip_repo/RegisterControl_leds_1_0/` | IP AXI-Lite propia: registros MODE (0x00) y VALUE (0x04) |
| `tb/` | Testbenches GHDL y modelos de FIFO/broadcaster |
| `constraints/arty_z7_20_c.xdc` | Pines de la Etapa 1 (reloj 125 MHz, sw, btn, led, tick) |
| `constraints/arty_z7_20_bd.xdc` | Pines de la Etapa 3 (solo led/tick; reloj del PS) |
| `spec/bd_spec.json` | **Fuente de verdad** del BD: bloques, parámetros, direcciones, PS7 |
| `scripts/generate_bd_tcl.py` | Genera `build_bd.tcl` desde la spec |
| `scripts/build_bd.tcl` | Crea/valida/sintetiza el BD y exporta el `.xsa` |
| `scripts/etapa1.tcl` | Proyecto RTL, síntesis, implementación y bitstream |
| `scripts/package_ip.tcl` | Empaqueta la IP AXI-Lite en el repositorio de IP |
| `scripts/verify_bd.py` | Verificador estático spec ↔ Tcl (**157 comprobaciones**) |

### `vitis/` — software sin sistema operativo

| Ruta | Función |
|---|---|
| `scripts/create_platform.tcl` | Crea plataforma y BSPs (standalone + FreeRTOS) desde el XSA |
| `baremetal/main_baremetal.c` | Menú por UART, registros AXI-Lite y prueba DMA 16/16 |
| `freertos/main_freertos.c` | Tres tareas (`uart_rx`, `cli`, `heartbeat`) y la misma prueba DMA |
| `tests/` | Prueba del algoritmo y stubs para compilar en host |

### `petalinux/` — Linux embebido

| Ruta | Función |
|---|---|
| `scripts/create_project.sh` | Crea el proyecto (XSA recomendado; BSP aceptado como alternativa) |
| `scripts/build_project.sh` | `petalinux-build` |
| `scripts/package_boot.sh` | `petalinux-package --boot` → `BOOT.BIN` |
| `scripts/sd_prepare.sh` | Reparticiona/formatea la SD y copia la imagen (**solo con autorización**) |
| `scripts/bit2bin.py` | Convierte `.bit` de Vivado al `.bin` que espera FPGA Manager |
| `scripts/load_overlay.sh` / `unload_overlay.sh` | Cargan/descargan el overlay por configfs |
| `overlay/mi_diseno.dts` | Overlay que asocia `mi_diseno.bin` a `/fpga-full` |
| `overlay/system-user.dtsi` | Reserva `0x1C000000–0x1C100000` (`no-map`) para los buffers DMA |
| `overlay/test_reserved_memory.dts` | Device tree de prueba del `reserved-memory` |
| `app/fpga_ctl.{h,c}`, `app/main.c` | App Linux: `mmap` de registros/DMA, menú y carga del bitstream |
| `tests/` | Pruebas de `bit2bin` y del algoritmo |

### `vm/` — entorno de desarrollo

Scripts para arrancar la VM KVM (QEMU), acceder por SSH/RDP/VNC, instalar XFCE +
xrdp y cargar el entorno de Vivado/Vitis/PetaLinux. Ver
[`ACCESO_VM.md`](ACCESO_VM.md). Los nombres internos `pynq-vm` y
`~/VMs/pynq-z1-2022.2/` son **históricos** y se conservan para no romper la
instalación existente; el target es la Arty Z7-20.

### `docs/` — documentación y evidencia

| Documento | Contenido |
|---|---|
| `guia_completa.md` | Guía del laboratorio adaptada a la Arty Z7-20 |
| `ESTADO.md` | Nivel de verificación de cada entregable |
| `CHECKLIST_ESTUDIANTE.md` | Orden de ejecución con comandos |
| `HALLAZGOS_GUIA.md` | Inconsistencias, decisiones y hallazgos |
| `ERRORES_INTENCIONALES.md` | Huecos `<???>` y sus correcciones |
| `INSTALACION_2022.2.md` | Instalación de Vivado/Vitis/PetaLinux y board files |
| `ACCESO_VM.md` | Uso diario de la VM |
| `respuestas.md` | Respuestas razonadas a las preguntas de la guía |

## 6. Mapa de direcciones (no cambia)

| Periférico | Dirección |
|---|---|
| `RegisterControl_leds` (MODE/VALUE) | `0x43C00000` |
| AXI DMA MM2S (`axi_dma_reception`) | `0x40400000` |
| AXI DMA S2MM (`axi_dma_transmission`) | `0x40410000` |
| Buffer TX (DMA) | `0x1C000000` |
| Buffer RX (DMA) | `0x1C001000` |

## 7. Limitaciones conocidas

- **No se reejecutó Vivado/Vitis/PetaLinux** después de la migración. Todo lo
  marcado **SOLO GENERADO** debe repetirse en la VM antes de afirmar que la Arty
  Z7-20 funciona.
- El jumper exacto de boot mode y el silkscreen pueden variar según la revisión
  de la placa; usa la **Reference Manual** de Digilent para tu revisión. La
  posición necesaria para este laboratorio es **SD**.
- La UART de la Arty Z7-20 aparece como **dos** puertos USB serie (JTAG y UART).
  Prueba ambos si el primero no muestra el arranque; el correcto es el que
  imprime texto a 115200 8N1.
- La diferencia del preset DDR (`0x00100000` vs `0x00000000`) está explicada en
  la sección 3; si en el futuro se usa el preset de la placa sin las propiedades
  explícitas, hay que revisar el device tree y las direcciones de los buffers.
