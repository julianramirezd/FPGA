#!/usr/bin/env bash
# ==============================================================================
# Script de compilación de proyecto PetaLinux 2022.2
# Target: PYNQ-Z2 (Digilent)
# Nivel de verificación: SOLO GENERADO (Sigue la guía del estudiante; no probado con PetaLinux)
# ==============================================================================
set -euo pipefail

PROJECT_DIR="${1:-pynq_z2}"

if [ ! -d "$PROJECT_DIR" ]; then
    echo "ERROR: No existe el directorio de proyecto $PROJECT_DIR."
    echo "Ejecute primero create_project.sh"
    exit 1
fi

echo "==> [PETALINUX] Iniciando petalinux-build en $PROJECT_DIR..."
cd "$PROJECT_DIR"
petalinux-build

echo "==> [PETALINUX] Compilación finalizada exitosamente."
