#!/usr/bin/env bash
# ==============================================================================
# Script de creación de proyecto PetaLinux 2022.2 a partir del BSP
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
# ==============================================================================
set -euo pipefail

PETALINUX_SETTINGS="/opt/petalinux/2022.2/settings.sh"
BSP_PATH="${1:-../ProcesamientoAvanzadoFPGA/PracticaInstrumentacion/PetalinuxFiles/pynq_z1.bsp}"
PROJECT_NAME="pynq_z1"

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
