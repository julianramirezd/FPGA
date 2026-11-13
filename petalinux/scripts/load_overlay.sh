#!/usr/bin/env bash
# ==============================================================================
# Script de carga de Device Tree Overlay y bitstream en Arty Z7-20 Linux
# Nivel de verificación: SOLO GENERADO / REQUIERE HARDWARE
# ==============================================================================
set -euo pipefail

BIN_FILE="${1:-mi_diseno.bin}"
DTBO_FILE="${2:-mi_diseno.dtbo}"
CONFIGFS_DIR="/sys/kernel/config/device-tree/overlays/full"
FPGA_STATE="/sys/class/fpga_manager/fpga0/state"

echo "==> [OVERLAY] Iniciando proceso de carga del overlay..."

# Verificar privilegios de superusuario
if [ "$EUID" -ne 0 ]; then
    echo "ERROR: Este script debe ejecutarse con sudo o como root."
    exit 1
fi

# Validar existencia de binarios
if [ ! -f "$BIN_FILE" ] || [ ! -f "$DTBO_FILE" ]; then
    echo "ERROR: No se encuentran $BIN_FILE o $DTBO_FILE en la ruta especificada."
    exit 1
fi

# 1. Copiar a /lib/firmware
echo "==> [1/4] Copiando $BIN_FILE y $DTBO_FILE a /lib/firmware/..."
cp "$BIN_FILE" "$DTBO_FILE" /lib/firmware/

# 2. Asegurar que no existe un overlay previo
if [ -d "$CONFIGFS_DIR" ]; then
    echo "AVISO: Overlay previo detectado en $CONFIGFS_DIR. Descargando primero..."
    rmdir "$CONFIGFS_DIR" || true
    sleep 1
fi

# 3. Aplicar overlay en ConfigFS
echo "==> [2/4] Registrando overlay en ConfigFS..."
mkdir -p "$CONFIGFS_DIR"
DTBO_NAME=$(basename "$DTBO_FILE")
echo -n "$DTBO_NAME" > "$CONFIGFS_DIR/path"

# 4. Verificar estado del FPGA Manager
echo "==> [3/4] Verificando estado en $FPGA_STATE..."
sleep 1
if [ -f "$FPGA_STATE" ]; then
    STATE=$(cat "$FPGA_STATE")
    echo "Estado reportado por fpga_manager: $STATE"
    if [ "$STATE" == "operating" ]; then
        echo "==> [4/4] ¡ÉXITO! FPGA Manager en estado 'operating'. PL configurada correctamente."
    else
        echo "ERROR: El estado de la FPGA no es 'operating' (es '$STATE')."
        echo "--- Últimas líneas de dmesg para diagnóstico ---"
        dmesg | tail -n 20
        exit 1
    fi
else
    echo "AVISO: $FPGA_STATE no existe en esta máquina. Verificación omitida (requiere hardware Zynq)."
fi

echo "==> Overlay cargado y listo."
