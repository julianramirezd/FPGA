#!/usr/bin/env bash
# ==============================================================================
# Script de creación de proyecto PetaLinux 2022.2
# Target: Arty Z7-20 (Digilent, xc7z020clg400-1)
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
#
# Uso recomendado (flujo XSA, el que se usa en este laboratorio):
#   ./petalinux/scripts/create_project.sh ./hardware_wrapper.xsa [nombre_proyecto]
#
# El XSA lo genera Vivado en la Fase 2 (build_bd.tcl) e incluye el bitstream,
# la configuración del PS7 (DDR3, UART0, SD0, QSPI) y el mapa de periféricos.
# PetaLinux importa ese hardware con "petalinux-config --get-hw-description".
#
# Uso alternativo (si tienes un BSP):
#   ./petalinux/scripts/create_project.sh /ruta/al/board.bsp [nombre_proyecto]
#
# Nota: no existe un BSP oficial de Arty Z7-20 para PetaLinux 2022.2. El BSP de
# Digilent del repositorio Petalinux-Arty-Z7-20 es de 2017.4 y no es compatible.
# Por eso el flujo principal es XSA + plantilla "zynq".
# ==============================================================================
set -euo pipefail

PETALINUX_SETTINGS="${PETALINUX_SETTINGS:-/home/julian/settings.sh}"
PROJECT_NAME="${PROJECT_NAME:-arty_z7_20}"
WITH_DTSI="${WITH_DTSI:-0}"

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    echo "Uso: $0 <hardware_wrapper.xsa | board.bsp> [nombre_proyecto]"
    echo "Ejemplo: $0 ./hardware_wrapper.xsa arty_z7_20"
    exit 1
fi

INPUT="$1"
PROJECT_NAME="${2:-$PROJECT_NAME}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

echo "==> [PETALINUX] Verificando entorno PetaLinux..."
if [ -f "$PETALINUX_SETTINGS" ]; then
    # settings.sh interpreta $1 como su propio directorio de instalación. Se
    # limpian los argumentos posicionales para que deduzca su ruta real; si no,
    # heredaría el XSA/nombre de proyecto y rompería el entorno.
    set --
    # shellcheck source=/dev/null
    source "$PETALINUX_SETTINGS"
else
    echo "AVISO: $PETALINUX_SETTINGS no encontrado. Asumiendo variables de entorno preconfiguradas."
fi

if ! command -v petalinux-create >/dev/null 2>&1; then
    echo "ERROR: petalinux-create no está en PATH. Ejecuta 'source \$PETALINUX_SETTINGS'."
    exit 1
fi

if [ -e "$PROJECT_NAME" ]; then
    echo "ERROR: ya existe '$PROJECT_NAME'. Bórralo o elige otro nombre."
    exit 1
fi

if [[ "$INPUT" == *.bsp ]]; then
    echo "==> [PETALINUX] Creando proyecto '$PROJECT_NAME' desde BSP: $INPUT..."
    petalinux-create -t project -s "$INPUT" -n "$PROJECT_NAME"
else
    if [ ! -f "$INPUT" ]; then
        echo "ERROR: no existe el XSA '$INPUT'."
        echo "       Genéralo primero con: vivado -mode batch -source vivado/scripts/build_bd.tcl"
        exit 1
    fi

    XSA_ABS="$(cd "$(dirname "$INPUT")" && pwd)/$(basename "$INPUT")"
    XSA_DIR="$(dirname "$XSA_ABS")"

    echo "==> [PETALINUX] Creando proyecto '$PROJECT_NAME' con plantilla zynq..."
    petalinux-create -t project --template zynq -n "$PROJECT_NAME"

    echo "==> [PETALINUX] Importando hardware desde $XSA_ABS..."
    (
        cd "$PROJECT_NAME"
        petalinux-config --get-hw-description="$XSA_DIR" --silentconfig
    )
fi

if [ "$WITH_DTSI" = "1" ]; then
    DTSI_DST="$PROJECT_NAME/project-spec/meta-user/recipes-bsp/device-tree/files/system-user.dtsi"
    echo "==> [PETALINUX] Instalando reserved-memory (system-user.dtsi)..."
    mkdir -p "$(dirname "$DTSI_DST")"
    cp "$REPO_DIR/petalinux/overlay/system-user.dtsi" "$DTSI_DST"
fi

echo "==> [PETALINUX] Proyecto creado en ./$PROJECT_NAME."
echo "    Siguiente paso: ./petalinux/scripts/build_project.sh $PROJECT_NAME"
