#!/usr/bin/env bash
# ==============================================================================
# Laboratorio RTL -> FPGA: construye TODO el flujo de Vivado + Vitis.
#
#   Etapa 1  RTL puro (top_leds)         -> bitstream de LEDs por switches
#   Etapa 2  IP AXI-Lite                 -> xilinx.com:user:RegisterControl_leds:1.0
#   Etapa 3  Block Design + DMA          -> hardware_wrapper.xsa con bitstream
#   Sesion 2 Plataforma + apps de Vitis  -> main_baremetal.elf / main_freertos.elf
#
# NO ejecuta PetaLinux (se deja fuera a peticion del estudiante).
#
# Uso (dentro de la VM, desde la raiz del proyecto):
#   ./build_vivado_vitis.sh              # flujo completo
#   ./build_vivado_vitis.sh --skip-etapa1
#   ./build_vivado_vitis.sh --only-hw    # solo Vivado (etapas 1, 2 y 3)
#   ./build_vivado_vitis.sh --only-vitis # solo plataforma y apps (requiere XSA)
#
# Variables opcionales:
#   XILINX_SETTINGS  ruta a settings64.sh (por defecto ~/Xilinx/Vivado/2022.2)
# ==============================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

VDIR="${XILINX_SETTINGS:-$HOME/Xilinx/Vivado/2022.2/settings64.sh}"
if [[ ! -f "$VDIR" ]]; then
    echo "ERROR: no existe $VDIR. Ajusta XILINX_SETTINGS." >&2
    exit 1
fi
# shellcheck disable=SC1090
source "$VDIR" >/dev/null 2>&1 || true

mkdir -p logs
DO_ETAPA1=1
DO_HW=1
DO_VITIS=1

for arg in "$@"; do
    case "$arg" in
        --skip-etapa1) DO_ETAPA1=0 ;;
        --only-hw)     DO_VITIS=0 ;;
        --only-vitis)  DO_ETAPA1=0; DO_HW=0 ;;
        -h|--help)     sed -n '2,24p' "$0"; exit 0 ;;
        *) echo "Argumento desconocido: $arg" >&2; exit 2 ;;
    esac
done

run_vivado() {
    local script="$1" log="$2"
    echo "==> Vivado: $script"
    vivado -mode batch -nojournal -log "logs/$log.log" -source "$script" \
        | tee "logs/$log.out"
}

run_xsct() {
    local script="$1" log="$2"
    echo "==> XSCT: $script"
    env -u DISPLAY xsct "$script" | tee "logs/$log.out"
}

if (( DO_ETAPA1 )); then
    echo "=============================================================="
    echo " Etapa 1: RTL puro (top_leds) + sintesis + bitstream"
    echo "=============================================================="
    run_vivado vivado/scripts/etapa1.tcl etapa1
fi

if (( DO_HW )); then
    echo "=============================================================="
    echo " Etapa 2: empaquetado del IP AXI-Lite"
    echo "=============================================================="
    run_vivado vivado/scripts/package_ip.tcl package_ip

    echo "=============================================================="
    echo " Etapa 3: Block Design, sintesis, implementacion y XSA"
    echo "=============================================================="
    run_vivado vivado/scripts/build_bd.tcl build_bd
    test -f hardware_wrapper.xsa || { echo "ERROR: falta hardware_wrapper.xsa" >&2; exit 1; }
fi

if (( DO_VITIS )); then
    echo "=============================================================="
    echo " Sesion 2: plataforma Vitis (standalone + FreeRTOS)"
    echo "=============================================================="
    run_xsct vitis/scripts/create_platform.tcl vitis_create

    echo "=============================================================="
    echo " Sesion 2: aplicaciones bare-metal y FreeRTOS"
    echo "=============================================================="
    run_xsct vitis/scripts/build_apps.tcl vitis_apps
fi

echo "=============================================================="
echo " Flujo terminado. Artefactos principales:"
echo "   hardware_wrapper.xsa"
echo "   vitis/workspace/main_baremetal/Debug/main_baremetal.elf"
echo "   vitis/workspace/main_freertos/Debug/main_freertos.elf"
echo "=============================================================="
