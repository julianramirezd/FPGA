#!/usr/bin/env bash
# ==============================================================================
# Script de empaquetado BOOT.BIN para Arty Z7-20 en PetaLinux 2022.2
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
#
# BOOT.BIN para Zynq-7000 = FSBL + bitstream + U-Boot. La Arty Z7-20 arranca
# este binario desde la partición FAT32 de la microSD (modo de boot SD).
# ==============================================================================
set -euo pipefail

PROJECT_DIR="${1:-arty_z7_20}"
PETALINUX_SETTINGS="${PETALINUX_SETTINGS:-/home/julian/settings.sh}"

if [ ! -d "$PROJECT_DIR" ]; then
    echo "ERROR: No existe el directorio de proyecto $PROJECT_DIR."
    exit 1
fi

if [ -f "$PETALINUX_SETTINGS" ]; then
    # settings.sh interpreta $1 como su propio directorio de instalación:
    # se limpian los argumentos posicionales antes de cargarlo.
    set --
    # shellcheck source=/dev/null
    source "$PETALINUX_SETTINGS"
fi

cd "$PROJECT_DIR"

for f in images/linux/zynq_fsbl.elf images/linux/system.bit; do
    if [ ! -f "$f" ]; then
        echo "ERROR: falta $f. Ejecuta build_project.sh primero."
        exit 1
    fi
done

echo "==> [PETALINUX] Empaquetando BOOT.BIN con FSBL, bitstream y U-Boot..."
petalinux-package --boot --format BIN \
    --fsbl images/linux/zynq_fsbl.elf \
    --fpga images/linux/system.bit \
    --u-boot --force

echo "==> [PETALINUX] BOOT.BIN generado en $PROJECT_DIR/images/linux/BOOT.BIN"
ls -lh images/linux/BOOT.BIN
