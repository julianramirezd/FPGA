#!/usr/bin/env bash
# ==============================================================================
# Script de empaquetado BOOT.BIN para PYNQ-Z1 en PetaLinux 2022.2
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
# ==============================================================================
set -euo pipefail

PROJECT_DIR="${1:-pynq_z1}"

if [ ! -d "$PROJECT_DIR" ]; then
    echo "ERROR: No existe el directorio de proyecto $PROJECT_DIR."
    exit 1
fi

cd "$PROJECT_DIR"

echo "==> [PETALINUX] Empaquetando BOOT.BIN con FSBL, bitstream de referencia y U-Boot..."
petalinux-package --boot --format BIN \
    --fsbl images/linux/zynq_fsbl.elf \
    --fpga images/linux/system.bit \
    --u-boot --force

echo "==> [PETALINUX] BOOT.BIN generado en $PROJECT_DIR/images/linux/BOOT.BIN"
