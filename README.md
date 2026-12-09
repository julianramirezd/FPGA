# Laboratorio "de RTL a Linux embebido" — Digilent Arty Z7-20

Proyecto del laboratorio (Vivado + Vitis + PetaLinux 2022.2) migrado de
PYNQ-Z1/PYNQ-Z2 a la **Digilent Arty Z7-20** (`xc7z020clg400-1`).

- **Migración, requisitos, flujo paso a paso y función de cada parte:**
  [`docs/MIGRACION_ARTY_Z7_20.md`](docs/MIGRACION_ARTY_Z7_20.md)
- **Guía completa del laboratorio:** [`docs/guia_completa.md`](docs/guia_completa.md)
- **Estado de verificación de cada entregable:** [`docs/ESTADO.md`](docs/ESTADO.md)
- **Checklist de ejecución:** [`docs/CHECKLIST_ESTUDIANTE.md`](docs/CHECKLIST_ESTUDIANTE.md)
- **Instalación de Vivado/Vitis/PetaLinux y board files:**
  [`docs/INSTALACION_2022.2.md`](docs/INSTALACION_2022.2.md)
- **Acceso a la VM de desarrollo:** [`docs/ACCESO_VM.md`](docs/ACCESO_VM.md)
- **Ejecución del flujo Vivado + Vitis en la VM (sin PetaLinux):**
  [`docs/EJECUCION_VM.md`](docs/EJECUCION_VM.md)
- **Capturas de pantalla en Vivado (IP Packager, Address Editor, DMA, FIFO…):**
  [`docs/CAPTURAS_VIVADO.md`](docs/CAPTURAS_VIVADO.md)

## Construcción automática en la VM (Vivado + Vitis)

Todo el flujo de herramientas AMD se ejecuta con un solo comando dentro de la
VM (Ubuntu 22.04, Vivado/Vitis 2022.2):

```bash
cd ~/FPGA
./build_vivado_vitis.sh              # etapas 1-3 + plataforma + apps Vitis
# ./build_vivado_vitis.sh --only-hw    # solo Vivado
# ./build_vivado_vitis.sh --only-vitis # solo Vitis (usa el XSA existente)
```

La parte de **PetaLinux no se ejecuta** en este flujo (se conserva en
`petalinux/` como material del laboratorio).

## Estado en una línea

RTL, testbenches, verificador del Block Design, overlays y app Linux están
verificados en este equipo (**182/182** comprobaciones, 6/6 testbenches GHDL).
La síntesis/bitstream para la Arty Z7-20, el `BOOT.BIN` de PetaLinux y la
ejecución en placa también se han ejecutado; incluye control por AXI-Lite de
los LEDs RGB LD4/LD5 (color y semiperiodo de parpadeo). Ver
[`docs/ESTADO.md`](docs/ESTADO.md).

## Estructura

```
vivado/      RTL, IP AXI-Lite, Block Design, constraints y scripts
vitis/       apps bare-metal y FreeRTOS + scripts de plataforma
petalinux/   scripts de imagen Linux, app, overlays y bit2bin.py
vm/          scripts de la VM Ubuntu 22.04 con Vivado/Vitis/PetaLinux
docs/        guía, estado, instalación, hallazgos y respuestas
```
