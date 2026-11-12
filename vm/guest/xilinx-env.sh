# shellcheck shell=bash
# Entorno de Vivado / Vitis / PetaLinux para la VM PYNQ.
# Se sourcea desde ~/.bashrc (bloque "pynq-vm xilinx env") y, por tanto,
# está disponible en terminales SSH y en la sesión XFCE de xrdp.
#
# Si tu instalación vive en otra ruta, edita las listas de abajo.

# Evitar cargarlo dos veces en la misma shell.
if [ -n "${PYNQ_VM_XILINX_ENV_LOADED:-}" ]; then
  return 0 2>/dev/null || true
fi
PYNQ_VM_XILINX_ENV_LOADED=1

_source_if_missing() {
  # _source_if_missing <comando> <settings.sh>...
  local cmd="$1"
  shift
  command -v "$cmd" >/dev/null 2>&1 && return 0
  local f
  for f in "$@"; do
    if [ -f "$f" ]; then
      # shellcheck disable=SC1090
      . "$f"
      return 0
    fi
  done
  return 1
}

# 1) Script de entorno propio del estudiante (recomendado).
if [ -f "$HOME/settings.sh" ]; then
  # shellcheck disable=SC1091
  . "$HOME/settings.sh"
fi

# 2) Rutas típicas de instalación (Vivado + Vitis 2022.2).
_source_if_missing vivado \
  "$HOME/Xilinx/Vivado/2022.2/settings64.sh" \
  "/opt/Xilinx/Vivado/2022.2/settings64.sh" \
  "/tools/Xilinx/Vivado/2022.2/settings64.sh"

_source_if_missing vitis \
  "$HOME/Xilinx/Vitis/2022.2/settings64.sh" \
  "/opt/Xilinx/Vitis/2022.2/settings64.sh" \
  "/tools/Xilinx/Vitis/2022.2/settings64.sh"

# 3) PetaLinux 2022.2.
_source_if_missing petalinux-build \
  "$HOME/petalinux/2022.2/settings.sh" \
  "/opt/petalinux/2022.2/settings.sh" \
  "$HOME/PetaLinux/2022.2/settings.sh" \
  "/tools/petalinux/2022.2/settings.sh"

export GDK_BACKEND="${GDK_BACKEND:-x11}"
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-xcb}"

# En xrdp no hay OpenGL acelerado. Forzar Mesa software evita cuelgues de
# Vivado; se puede desactivar con PYNQ_VM_FORCE_SOFTWARE_GL=0.
if [ "${PYNQ_VM_FORCE_SOFTWARE_GL:-1}" = "1" ] && [ -n "${DISPLAY:-}" ]; then
  export LIBGL_ALWAYS_SOFTWARE=1
fi

unset -f _source_if_missing
