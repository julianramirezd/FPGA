#!/usr/bin/env bash
# ==============================================================================
# Script de descarga de Device Tree Overlay en Arty Z7-20 Linux
# Nivel de verificación: SOLO GENERADO / REQUIERE HARDWARE
# ==============================================================================
set -euo pipefail

CONFIGFS_DIR="/sys/kernel/config/device-tree/overlays/full"

if [ "$EUID" -ne 0 ]; then
    echo "ERROR: Este script debe ejecutarse con sudo o como root."
    exit 1
fi

echo "==> [OVERLAY] Descargando overlay..."
if [ -d "$CONFIGFS_DIR" ]; then
    rmdir "$CONFIGFS_DIR"
    echo "==> Overlay descargado exitosamente de $CONFIGFS_DIR."
else
    echo "AVISO: No hay overlay activo en $CONFIGFS_DIR."
fi
