#!/usr/bin/env bash
# Copia y ejecuta dentro de la VM el instalador del escritorio XFCE + xrdp.
# Se ejecuta desde Fedora, con la VM arrancada y SSH disponible.
#
# Uso:
#   ./setup-guest-from-host.sh
#   VM_USER=otro ./setup-guest-from-host.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM_USER="${VM_USER:-julian}"
SSH_PORT="${VM_SSH_PORT:-2222}"
SSH_OPTS=(-p "$SSH_PORT" -o StrictHostKeyChecking=accept-new)
SCP_OPTS=(-P "$SSH_PORT" -o StrictHostKeyChecking=accept-new)
if [ -f "$HOME/.ssh/id_ed25519" ]; then
  SSH_OPTS+=(-i "$HOME/.ssh/id_ed25519" -o IdentitiesOnly=yes)
  SCP_OPTS+=(-i "$HOME/.ssh/id_ed25519" -o IdentitiesOnly=yes)
fi

echo "Arrancando la VM si hace falta..."
"$SCRIPT_DIR/launch_vm.sh" || true

echo "Comprobando SSH en 127.0.0.1:$SSH_PORT..."
for _ in $(seq 1 60); do
  if ssh "${SSH_OPTS[@]}" -o ConnectTimeout=3 -o BatchMode=yes \
      "${VM_USER}@127.0.0.1" true 2>/dev/null; then
    break
  fi
  sleep 1
done

if ! ssh "${SSH_OPTS[@]}" -o ConnectTimeout=5 -o BatchMode=yes \
    "${VM_USER}@127.0.0.1" true 2>/dev/null; then
  cat >&2 <<EOF
No puedo entrar por SSH en 127.0.0.1:$SSH_PORT.

Comprueba que la VM esté arrancada con ./launch_vm.sh (reenvía el puerto 22)
y que tu clave pública esté en ~/.ssh/authorized_keys de la VM.
También puedes entrar por VNC y ejecutar el instalador a mano:
  ./connect.sh --vnc
  # dentro de la VM:
  scp ...   # o copia vm/guest/setup-rdp.sh
  sudo bash setup-rdp.sh
EOF
  exit 1
fi

echo "Copiando instaladores a la VM..."
scp "${SCP_OPTS[@]}" \
  "$SCRIPT_DIR/guest/setup-rdp.sh" \
  "$SCRIPT_DIR/guest/xilinx-env.sh" \
  "${VM_USER}@127.0.0.1:~/"

echo "Instalando XFCE + xrdp (pedirá tu contraseña de sudo)..."
ssh "${SSH_OPTS[@]}" -t "${VM_USER}@127.0.0.1" \
  "sudo bash ~/setup-rdp.sh"

cat <<EOF

Listo. Ahora abre el escritorio con:
  $SCRIPT_DIR/connect.sh

El usuario RDP es '${VM_USER}' y la contraseña es la misma de la VM (PAM).
EOF
