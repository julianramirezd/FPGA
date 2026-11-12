#!/usr/bin/env bash
# ==============================================================================
# Script de creación de proyecto PetaLinux 2022.2 a partir del BSP
# Target: PYNQ-Z2 (Digilent)
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
#
# NOTA: no existe un BSP "pynq_z2.bsp" oficial. La configuración del PS7 de la
# PYNQ-Z2 es idéntica a la de la PYNQ-Z1 (mismo SoC xc7z020clg400-1, mismo
# DDR3 MT41J256M16 RE-125, mismo MIO/UART0/SD0/QSPI), por lo que se reutiliza
# el BSP del docente (pynq_z1.bsp) indicando la ruta como primer argumento.
# ==============================================================================
set -euo pipefail

PETALINUX_SETTINGS="${PETALINUX_SETTINGS:-/home/julian/settings.sh}"
BSP_PATH="${1:-./pynq_z1.bsp}"
PROJECT_NAME="${2:-pynq_z2}"

echo "==> [PETALINUX] Verificando entorno PetaLinux..."
if [ -f "$PETALINUX_SETTINGS" ]; then
    # shellcheck source=/dev/null
    source "$PETALINUX_SETTINGS"
else
    echo "AVISO: $PETALINUX_SETTINGS no encontrado. Asumiendo variables de entorno preconfiguradas."
fi

echo "==> [PETALINUX] Creando proyecto '$PROJECT_NAME' desde BSP: $BSP_PATH..."
petalinux-create -t project -s "$BSP_PATH" -n "$PROJECT_NAME"

echo "==> [PETALINUX] Proyecto creado en ./$PROJECT_NAME."
