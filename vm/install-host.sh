#!/usr/bin/env bash
# Instala en Fedora los accesos cómodos a la VM:
#   - alias SSH "pynq-vm" en ~/.ssh/config
#   - lanzador en el menú de aplicaciones (~/.local/share/applications)
#   - unidad systemd de usuario (sin activar salvo --autostart)
#
# Uso:
#   ./install-host.sh
#   ./install-host.sh --autostart   # arranca la VM al iniciar sesión
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_USER="${VM_USER:-julian}"
SSH_PORT="${VM_SSH_PORT:-2222}"
AUTOSTART=0
case "${1:-}" in
  --autostart) AUTOSTART=1 ;;
  -h|--help)
    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
  "") ;;
  *) echo "Opción desconocida: $1" >&2; exit 2 ;;
esac

echo "==> Alias SSH 'pynq-vm'..."
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/config"
chmod 600 "$HOME/.ssh/config"
if grep -qE '^Host[[:space:]]+pynq-vm([[:space:]]|$)' "$HOME/.ssh/config"; then
  echo "    Ya existe; no se modifica."
else
  cat >>"$HOME/.ssh/config" <<EOF

Host pynq-vm
  HostName 127.0.0.1
  Port ${SSH_PORT}
  User ${VM_USER}
  IdentityFile ~/.ssh/id_ed25519
  IdentitiesOnly yes
  ServerAliveInterval 30
  ServerAliveCountMax 3
  Compression no
  ForwardX11 no
EOF
  echo "    Añadido a ~/.ssh/config"
fi

echo "==> Lanzador de aplicación..."
APPDIR="$HOME/.local/share/applications"
mkdir -p "$APPDIR"
cat >"$APPDIR/pynq-vm.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=FPGA VM (Vivado/Vitis)
Comment=Arranca la VM y abre el escritorio remoto RDP
Exec=${SCRIPT_DIR}/connect.sh
Icon=applications-engineering
Terminal=false
Categories=Development;Electronics;
Keywords=vivado;vitis;petalinux;fpga;arty;vm;
StartupNotify=true
EOF
chmod 644 "$APPDIR/pynq-vm.desktop"
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPDIR" >/dev/null 2>&1 || true
fi
echo "    ${APPDIR}/pynq-vm.desktop"

echo "==> Unidad systemd de usuario..."
UNITDIR="$HOME/.config/systemd/user"
mkdir -p "$UNITDIR"
cat >"$UNITDIR/pynq-vm.service" <<EOF
[Unit]
Description=VM FPGA-Z2 (Vivado/Vitis/PetaLinux)

[Service]
Type=forking
PIDFile=%t/pynq-vm/qemu.pid
ExecStart=${SCRIPT_DIR}/launch_vm.sh
ExecStop=${SCRIPT_DIR}/stop_vm.sh
TimeoutStartSec=30
TimeoutStopSec=90
Restart=no

[Install]
WantedBy=default.target
EOF
systemctl --user daemon-reload >/dev/null 2>&1 || true
echo "    ${UNITDIR}/pynq-vm.service"

if [ "$AUTOSTART" -eq 1 ]; then
  systemctl --user enable pynq-vm.service
  echo "==> Autoarranque activado (se lanzará en el próximo inicio de sesión)."
else
  echo "    Para autoarrancar: ./install-host.sh --autostart"
fi

echo
echo "Listo. Abre 'FPGA VM (Vivado/Vitis)' en el menú de aplicaciones"
echo "o ejecuta: ${SCRIPT_DIR}/connect.sh"
