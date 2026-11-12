#!/usr/bin/env bash
# Arranca (si hace falta) la VM PYNQ y abre el escritorio remoto RDP con Remmina.
#
# Uso:
#   ./connect.sh            # arranca la VM y abre RDP
#   ./connect.sh --ssh      # arranca la VM y abre una terminal SSH
#   ./connect.sh --vnc      # consola VNC de emergencia (Remmina)
#   ./connect.sh --status   # estado de la VM y de los puertos
#   ./connect.sh --no-start # no arranca la VM; solo conecta si ya está viva
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_DIR="${VM_DIR:-$HOME/VMs/pynq-z1-2022.2}"
DISK="${DISK:-$VM_DIR/ubuntu-jammy.qcow2}"
VM_USER="${VM_USER:-julian}"
SSH_PORT="${VM_SSH_PORT:-2222}"
RDP_PORT="${VM_RDP_PORT:-3389}"
VNC_DISPLAY="${VM_VNC_DISPLAY-1}"
if [ -n "$VNC_DISPLAY" ]; then
  VNC_PORT=$((5900 + VNC_DISPLAY))
else
  VNC_PORT=""
fi
RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}/pynq-vm"
PIDFILE="$RUN_DIR/qemu.pid"
RDP_PROFILE="$RUN_DIR/pynq-vm.remmina"
VNC_PROFILE="$RUN_DIR/pynq-vm-vnc.remmina"

ACTION=rdp
NO_START=0

usage() {
  sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
}

while (($#)); do
  case "$1" in
    --ssh)      ACTION=ssh ;;
    --vnc)      ACTION=vnc ;;
    --status)   ACTION=status ;;
    --no-start) NO_START=1 ;;
    -h|--help)  usage; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

vm_pid() {
  local pid=""
  if [ -f "$PIDFILE" ]; then
    pid="$(cat "$PIDFILE" 2>/dev/null || true)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      echo "$pid"; return 0
    fi
  fi
  pgrep -f "qemu-system-x86_64.*$(basename "$DISK")" 2>/dev/null | head -n1 || true
}

port_open() {
  timeout 1 bash -c "exec 3<>/dev/tcp/127.0.0.1/$1" 2>/dev/null
}

wait_port() {
  local port="$1" timeout="${2:-90}" i
  for ((i = 0; i < timeout; i++)); do
    port_open "$port" && return 0
    sleep 1
  done
  return 1
}

show_status() {
  local pid
  pid="$(vm_pid)"
  if [ -n "$pid" ]; then
    echo "VM: en ejecución (PID $pid)"
  else
    echo "VM: detenida"
  fi
  for p in "$SSH_PORT" "$RDP_PORT"; do
    if port_open "$p"; then
      echo "  puerto $p: abierto"
    else
      echo "  puerto $p: cerrado"
    fi
  done
  if [ -n "$VNC_PORT" ]; then
    if port_open "$VNC_PORT"; then
      echo "  puerto $VNC_PORT (VNC): abierto"
    else
      echo "  puerto $VNC_PORT (VNC): cerrado"
    fi
  fi
}

ensure_running() {
  local pid out
  pid="$(vm_pid)"
  if [ -n "$pid" ]; then
    return 0
  fi
  if [ "$NO_START" -eq 1 ]; then
    echo "La VM no está en ejecución y se pidió --no-start." >&2
    exit 1
  fi
  if ! out="$("$SCRIPT_DIR/launch_vm.sh" 2>&1)"; then
    echo "$out" >&2
    exit 1
  fi
  echo "$out" | tail -n 6
}

write_rdp_profile() {
  mkdir -p "$RUN_DIR"
  cat >"$RDP_PROFILE" <<EOF
[remmina]
name=PYNQ VM (Vivado/Vitis)
protocol=RDP
server=127.0.0.1:${RDP_PORT}
username=${VM_USER}
domain=
colordepth=32
quality=9
viewmode=1
window_maximize=1
disableclipboard=0
disablepasswordstoring=0
ignore-tls-errors=1
enable-autostart=0
ssh_tunnel_enabled=0
disableserverinput=0
disableserverbell=0
notes_text=VM Ubuntu 22.04 con Vivado/Vitis/PetaLinux 2022.2
group=PYNQ
EOF
}

write_vnc_profile() {
  mkdir -p "$RUN_DIR"
  cat >"$VNC_PROFILE" <<EOF
[remmina]
name=PYNQ VM (consola VNC)
protocol=VNC
server=127.0.0.1:${VNC_PORT}
username=
colordepth=16
quality=1
viewmode=1
window_maximize=0
disableclipboard=1
enable-autostart=0
EOF
}

open_remmina() {
  local profile="$1"
  command -v remmina >/dev/null 2>&1 || {
    echo "Remmina no está instalado (sudo dnf install remmina)." >&2
    echo "Perfil generado en: $profile" >&2
    exit 1
  }
  setsid remmina -c "$profile" >/dev/null 2>&1 &
  disown 2>/dev/null || true
}

case "$ACTION" in
  status)
    show_status
    exit 0
    ;;
  ssh)
    ensure_running
    if ! wait_port "$SSH_PORT" 90; then
      echo "El puerto SSH $SSH_PORT no respondió. Revisa la VM por VNC (./connect.sh --vnc)." >&2
      exit 1
    fi
    if [ -f "$HOME/.ssh/id_ed25519" ]; then
      exec ssh -p "$SSH_PORT" -i "$HOME/.ssh/id_ed25519" \
        -o IdentitiesOnly=yes "${VM_USER}@127.0.0.1"
    fi
    exec ssh -p "$SSH_PORT" "${VM_USER}@127.0.0.1"
    ;;
  vnc)
    ensure_running
    if [ -z "$VNC_PORT" ]; then
      echo "VNC está desactivado (VM_VNC_DISPLAY vacío)." >&2
      exit 1
    fi
    if ! wait_port "$VNC_PORT" 30; then
      echo "El puerto VNC $VNC_PORT no respondió." >&2
      exit 1
    fi
    write_vnc_profile
    open_remmina "$VNC_PROFILE"
    echo "Abriendo consola VNC en 127.0.0.1:$VNC_PORT..."
    ;;
  rdp)
    ensure_running
    if ! wait_port "$RDP_PORT" 120; then
      cat >&2 <<EOF
El puerto RDP $RDP_PORT no respondió todavía.

Si es la primera vez, instala el escritorio y xrdp dentro de la VM:
  $SCRIPT_DIR/setup-guest-from-host.sh

Mientras tanto puedes usar la consola VNC:
  $SCRIPT_DIR/connect.sh --vnc
EOF
      exit 1
    fi
    write_rdp_profile
    open_remmina "$RDP_PROFILE"
    echo "Abriendo escritorio RDP en 127.0.0.1:$RDP_PORT (usuario $VM_USER)..."
    ;;
esac
