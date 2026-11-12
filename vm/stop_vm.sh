#!/usr/bin/env bash
# Apaga la VM PYNQ de forma limpia (ACPI vía QMP).
#
# Uso:
#   ./stop_vm.sh           # pide apagado ACPI y espera hasta 60 s
#   ./stop_vm.sh --force   # si no responde, termina el proceso QEMU
set -euo pipefail

VM_DIR="${VM_DIR:-$HOME/VMs/pynq-z1-2022.2}"
DISK="${DISK:-$VM_DIR/ubuntu-jammy.qcow2}"
RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}/pynq-vm"
PIDFILE="$RUN_DIR/qemu.pid"
QMP_SOCK="$RUN_DIR/qmp.sock"

FORCE=0
case "${1:-}" in
  --force) FORCE=1 ;;
  -h|--help)
    sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
  "") ;;
  *) echo "Opción desconocida: $1" >&2; exit 2 ;;
esac

pid=""
if [ -f "$PIDFILE" ]; then
  pid="$(cat "$PIDFILE" 2>/dev/null || true)"
fi
if [ -z "$pid" ] || ! kill -0 "$pid" 2>/dev/null; then
  # VM lanzada a mano: buscar por el nombre del disco.
  pid="$(pgrep -f "qemu-system-x86_64.*${DISK##*/}" 2>/dev/null | head -n1 || true)"
fi

if [ -z "$pid" ] || ! kill -0 "$pid" 2>/dev/null; then
  echo "La VM no está en ejecución."
  rm -f "$PIDFILE" "$QMP_SOCK"
  exit 0
fi

echo "Solicitando apagado ACPI de la VM (PID $pid)..."
qmp_ok=0
if [ -S "$QMP_SOCK" ] && command -v python3 >/dev/null 2>&1; then
  if python3 - "$QMP_SOCK" <<'PY'
import json, socket, sys

path = sys.argv[1]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(3)
s.connect(path)
f = s.makefile("rwb", buffering=0)


def send(obj):
    f.write(json.dumps(obj).encode() + b"\n")
    # Leer hasta la respuesta con "return" o "error"; ignorar eventos.
    for _ in range(10):
        line = f.readline()
        if not line:
            raise RuntimeError("QMP cerró la conexión")
        msg = json.loads(line)
        if "return" in msg or "error" in msg:
            return msg
    raise RuntimeError("respuesta QMP inesperada")


json.loads(f.readline())          # saludo
send({"execute": "qmp_capabilities"})
send({"execute": "system_powerdown"})
s.close()
PY
  then
    qmp_ok=1
  fi
fi

if [ "$qmp_ok" -eq 0 ]; then
  if [ "$FORCE" -eq 0 ]; then
    echo "No hay canal QMP (la VM se lanzó a mano)." >&2
    echo "Apágala desde dentro (sudo poweroff) o usa --force (poco seguro)." >&2
    exit 1
  fi
  echo "Sin QMP; enviando SIGTERM a QEMU (puede no ser un apagado limpio)..." >&2
  kill -TERM "$pid" 2>/dev/null || true
fi

echo "Esperando a que termine QEMU..."
for _ in $(seq 1 60); do
  if ! kill -0 "$pid" 2>/dev/null; then
    echo "VM apagada."
    rm -f "$PIDFILE" "$QMP_SOCK"
    exit 0
  fi
  sleep 1
done

if [ "$FORCE" -eq 1 ]; then
  echo "No terminó en 60 s; enviando SIGTERM/SIGKILL..." >&2
  kill -TERM "$pid" 2>/dev/null || true
  sleep 5
  kill -KILL "$pid" 2>/dev/null || true
  rm -f "$PIDFILE" "$QMP_SOCK"
  echo "Proceso QEMU terminado por la fuerza." >&2
  exit 0
fi

echo "La VM no se apagó en 60 s. Revisa la consola VNC o usa --force." >&2
exit 1
