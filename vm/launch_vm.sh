#!/usr/bin/env bash
# Lanza la VM FPGA (Ubuntu 22.04 + Vivado/Vitis/PetaLinux) en segundo plano.
#
# Puertos (todos enlazados solo a 127.0.0.1 del host):
#   2222 -> 22   SSH
#   3389 -> 3389 RDP (xrdp + XFCE)
#   5901         VNC de QEMU (consola de emergencia, display :1)
#
# Variables útiles:
#   VM_DIR=...        directorio de la VM      (def. ~/VMs/pynq-z1-2022.2)
#   DISK=...          disco qcow2               (def. $VM_DIR/ubuntu-jammy.qcow2)
#   VM_CPUS=8         vCPUs                      (def. 8)
#   VM_MEM=12G        memoria                    (def. 12G)
#   VM_SSH_PORT=2222  puerto SSH en el host
#   VM_RDP_PORT=3389  puerto RDP en el host
#   VM_VNC_DISPLAY=1  display VNC (5900+N); vacío para desactivar
#   VM_USB_PASSTHROUGH=0  no pasar la Arty (0403:6010) a la VM (def. auto)
#
# Uso:
#   ./launch_vm.sh                 # arranca en segundo plano
#   ./launch_vm.sh --foreground    # arranca en primer plano (debug)
#   ./launch_vm.sh --dry-run       # solo muestra el comando QEMU
set -euo pipefail

VM_DIR="${VM_DIR:-$HOME/VMs/pynq-z1-2022.2}"
DISK="${DISK:-$VM_DIR/ubuntu-jammy.qcow2}"
VM_NAME="${VM_NAME:-pynq-z2-2022-2}"
VM_CPUS="${VM_CPUS:-8}"
VM_MEM="${VM_MEM:-12G}"
SSH_PORT="${VM_SSH_PORT:-2222}"
RDP_PORT="${VM_RDP_PORT:-3389}"
VNC_DISPLAY="${VM_VNC_DISPLAY-1}"   # OJO: ${VAR-default} respeta el valor vacío

RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}/pynq-vm"
PIDFILE="$RUN_DIR/qemu.pid"
QMP_SOCK="$RUN_DIR/qmp.sock"
LOG="$RUN_DIR/qemu.log"

DRY_RUN=0
FOREGROUND=0

usage() {
  sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'
}

while (($#)); do
  case "$1" in
    --dry-run)    DRY_RUN=1 ;;
    --foreground) FOREGROUND=1 ;;
    -h|--help)    usage; exit 0 ;;
    *)
      echo "Opción desconocida: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

die() { echo "ERROR: $*" >&2; exit 1; }

command -v qemu-system-x86_64 >/dev/null 2>&1 \
  || die "falta qemu-system-x86_64 (dnf install qemu-kvm)"
[ -e /dev/kvm ] && [ -r /dev/kvm ] && [ -w /dev/kvm ] \
  || die "no hay acceso a /dev/kvm; revisa el grupo kvm"
[ -f "$DISK" ] \
  || die "no existe el disco $DISK (ajusta VM_DIR o DISK)"

mkdir -p "$RUN_DIR"
chmod 700 "$RUN_DIR" 2>/dev/null || true

port_in_use() {
  local port="$1"
  ss -H -ltn 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${port}\$"
}

vm_pid() {
  local pid=""
  if [ -f "$PIDFILE" ]; then
    pid="$(cat "$PIDFILE" 2>/dev/null || true)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      echo "$pid"
      return 0
    fi
  fi
  # VM lanzada a mano: buscar por el nombre del disco.
  pgrep -f "qemu-system-x86_64.*${DISK##*/}" 2>/dev/null | head -n1 || true
}

if pid="$(vm_pid)" && [ -n "$pid" ]; then
  echo "La VM ya está en ejecución (PID $pid). No se relanza."
  echo "  SSH: ssh -p $SSH_PORT <usuario>@127.0.0.1"
  echo "  RDP: 127.0.0.1:$RDP_PORT (Remmina)"
  exit 0
fi

for port in "$SSH_PORT" "$RDP_PORT"; do
  if port_in_use "$port"; then
    die "el puerto $port ya está ocupado por otro proceso (revisa con: ss -ltnp)"
  fi
done
if [ -n "$VNC_DISPLAY" ] && port_in_use "$((5900 + VNC_DISPLAY))"; then
  die "el puerto VNC $((5900 + VNC_DISPLAY)) ya está ocupado"
fi

QEMU=(
  qemu-system-x86_64
  -name "$VM_NAME"
  -machine "q35,accel=kvm"
  -cpu host
  -smp "$VM_CPUS"
  -m "$VM_MEM"
  -drive "file=$DISK,if=virtio,cache=writeback,discard=unmap"
  -netdev "user,id=net0,hostfwd=tcp:127.0.0.1:${SSH_PORT}-:22,hostfwd=tcp:127.0.0.1:${RDP_PORT}-:3389"
  -device "virtio-net-pci,netdev=net0"
  -device virtio-vga
  -device qemu-xhci
  -device usb-tablet
  -boot c
  -display none
  -qmp "unix:${QMP_SOCK},server=on,wait=off"
  -pidfile "$PIDFILE"
)

# Consola VNC local de emergencia (solo 127.0.0.1).
if [ -n "$VNC_DISPLAY" ]; then
  QEMU+=(-vnc "127.0.0.1:${VNC_DISPLAY}")
fi

# USB passthrough para la Arty Z7-20: el conector "PROG UART" expone un
# FT2232H (0403:6010) con dos canales (JTAG + UART). Se pasa automaticamente
# solo si el dispositivo esta presente en el host. Desactivalo con
# VM_USB_PASSTHROUGH=0 (util si otro proceso necesita el puerto serie).
if [ "${VM_USB_PASSTHROUGH:-auto}" != "0" ]; then
  if lsusb -d 0403:6010 >/dev/null 2>&1; then
    echo "USB: passthrough Arty Z7-20 (FT2232H 0403:6010) habilitado."
    # shellcheck disable=SC2054  # comas dentro de un unico argumento de QEMU
    QEMU+=(-device usb-host,vendorid=0x0403,productid=0x6010)
  else
    echo "USB: Arty Z7-20 (0403:6010) no detectada en el host; sin passthrough."
  fi
fi

if [ "$FOREGROUND" -eq 0 ]; then
  QEMU+=(-daemonize -D "$LOG")
fi

if [ "$DRY_RUN" -eq 1 ]; then
  printf '%q ' "${QEMU[@]}"
  echo
  exit 0
fi

if [ "$FOREGROUND" -eq 1 ]; then
  echo "Arrancando la VM en primer plano (Ctrl+C para salir del proceso QEMU)..."
  exec "${QEMU[@]}"
fi

rm -f "$PIDFILE" "$QMP_SOCK"
if ! "${QEMU[@]}"; then
  echo "QEMU falló al arrancar. Últimas líneas del log:" >&2
  tail -n 30 "$LOG" 2>/dev/null >&2 || true
  exit 1
fi

# Esperar a que QEMU escriba el PID y siga vivo.
for _ in $(seq 1 20); do
  if [ -s "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    break
  fi
  sleep 0.5
done

pid="$(cat "$PIDFILE" 2>/dev/null || true)"
if [ -z "$pid" ] || ! kill -0 "$pid" 2>/dev/null; then
  echo "QEMU no quedó en ejecución. Log ($LOG):" >&2
  tail -n 30 "$LOG" 2>/dev/null >&2 || true
  exit 1
fi

vnc_info="desactivado"
if [ -n "$VNC_DISPLAY" ]; then
  vnc_info="127.0.0.1:$((5900 + VNC_DISPLAY)) (consola de emergencia)"
fi

cat <<EOF
VM en ejecución (PID $pid, ${VM_CPUS} vCPU, ${VM_MEM}).
  SSH : ssh -p $SSH_PORT <usuario>@127.0.0.1      (o: ssh pynq-vm)
  RDP : 127.0.0.1:$RDP_PORT                        (Remmina)
  VNC : $vnc_info
  Log : $LOG
  QMP : $QMP_SOCK (apagado limpio con ./stop_vm.sh)
Siguiente paso: ./connect.sh
EOF
