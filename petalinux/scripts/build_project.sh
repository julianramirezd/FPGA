#!/usr/bin/env bash
# ==============================================================================
# Script de compilación de proyecto PetaLinux 2022.2
# Target: Arty Z7-20 (Digilent)
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
# ==============================================================================
set -euo pipefail

PROJECT_DIR="${1:-arty_z7_20}"
PETALINUX_SETTINGS="${PETALINUX_SETTINGS:-/home/julian/settings.sh}"

if [ ! -d "$PROJECT_DIR" ]; then
    echo "ERROR: No existe el directorio de proyecto $PROJECT_DIR."
    echo "Ejecute primero create_project.sh"
    exit 1
fi

if [ -f "$PETALINUX_SETTINGS" ]; then
    # settings.sh interpreta $1 como su propio directorio de instalación:
    # se limpian los argumentos posicionales antes de cargarlo.
    set --
    # shellcheck source=/dev/null
    source "$PETALINUX_SETTINGS"
fi

echo "==> [PETALINUX] Iniciando petalinux-build en $PROJECT_DIR..."
cd "$PROJECT_DIR"
petalinux-build

echo "==> [PETALINUX] Compilación finalizada. Imágenes en $PROJECT_DIR/images/linux:"
ls -lh images/linux/image.ub images/linux/zynq_fsbl.elf images/linux/system.bit \
       images/linux/rootfs.tar.gz images/linux/boot.scr 2>/dev/null || true

echo "    Siguiente paso: ./petalinux/scripts/package_boot.sh $PROJECT_DIR"
