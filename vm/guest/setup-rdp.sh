#!/usr/bin/env bash
# Instala dentro de la VM Ubuntu 22.04 el escritorio XFCE y xrdp,
# y deja lista la sesión RDP del usuario.
#
# Uso (dentro de la VM):
#   sudo bash setup-rdp.sh
#
# Es idempotente: se puede repetir sin romper nada.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ejecútalo con sudo: sudo bash setup-rdp.sh" >&2
  exit 1
fi

TARGET_USER="${VM_USER:-${SUDO_USER:-}}"
if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = "root" ]; then
  echo "No puedo determinar el usuario destino. Usa: sudo VM_USER=julian bash setup-rdp.sh" >&2
  exit 1
fi

TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Usuario: $TARGET_USER ($TARGET_HOME)"

echo "==> Instalando paquetes (XFCE, xrdp, xorgxrdp, Mesa)..."
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  -o Dpkg::Options::=--force-confdef \
  -o Dpkg::Options::=--force-confold \
  xfce4 xfce4-terminal dbus-x11 xrdp xorgxrdp \
  x11-xserver-utils xauth mesa-utils libgl1-mesa-dri

echo "==> Permisos del certificado TLS de xrdp..."
# xrdp necesita leer /etc/ssl/private/ssl-cert-snakeoil.key (root:ssl-cert 640).
if id -u xrdp >/dev/null 2>&1; then
  usermod -aG ssl-cert xrdp 2>/dev/null \
    || adduser xrdp ssl-cert >/dev/null 2>&1 \
    || true
fi
# Reparar permisos por si el paquete los dejó restrictivos.
if [ -e /etc/ssl/private/ssl-cert-snakeoil.key ]; then
  chgrp ssl-cert /etc/ssl/private/ssl-cert-snakeoil.key 2>/dev/null || true
  chmod 640 /etc/ssl/private/ssl-cert-snakeoil.key 2>/dev/null || true
fi

echo "==> Configurando xrdp.ini (24 bpp + compresión)..."
if grep -qE '^;?max_bpp=' /etc/xrdp/xrdp.ini; then
  sed -i -E 's/^;?max_bpp=.*/max_bpp=24/' /etc/xrdp/xrdp.ini
else
  sed -i '/^\[Globals\]/a max_bpp=24' /etc/xrdp/xrdp.ini
fi
if grep -qE '^;?use_compression=' /etc/xrdp/xrdp.ini; then
  sed -i -E 's/^;?use_compression=.*/use_compression=yes/' /etc/xrdp/xrdp.ini
else
  sed -i '/^\[Globals\]/a use_compression=yes' /etc/xrdp/xrdp.ini
fi

echo "==> Creando ~/.xsession para XFCE..."
if [ -f "$TARGET_HOME/.xsession" ] && ! grep -q "pynq-vm" "$TARGET_HOME/.xsession"; then
  backup="$TARGET_HOME/.xsession.bak.$(date +%Y%m%d%H%M%S)"
  cp -a "$TARGET_HOME/.xsession" "$backup"
  echo "    Copia de seguridad: $backup"
fi
cat >"$TARGET_HOME/.xsession" <<'EOF'
#!/bin/sh
# pynq-vm: sesión XFCE para xrdp
export XDG_SESSION_TYPE=x11
export XDG_CURRENT_DESKTOP=XFCE
export GDK_BACKEND=x11
export QT_QPA_PLATFORM=xcb
# xrdp no ofrece GL acelerado; Mesa llvmpipe es más estable para Vivado.
export LIBGL_ALWAYS_SOFTWARE=1
unset WAYLAND_DISPLAY
# Sin apagado de pantalla por inactividad.
xset s off -dpms 2>/dev/null || true
exec dbus-launch --exit-with-session startxfce4
EOF
chmod 755 "$TARGET_HOME/.xsession"
chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.xsession"

echo "==> Instalando entorno Xilinx/PetaLinux para el usuario..."
if [ -f "$SCRIPT_DIR/xilinx-env.sh" ]; then
  install -d -m 755 -o "$TARGET_USER" -g "$TARGET_USER" "$TARGET_HOME/.config/pynq-vm"
  install -m 755 -o "$TARGET_USER" -g "$TARGET_USER" \
    "$SCRIPT_DIR/xilinx-env.sh" "$TARGET_HOME/.config/pynq-vm/xilinx-env.sh"
  if ! grep -q "pynq-vm xilinx env" "$TARGET_HOME/.bashrc" 2>/dev/null; then
    cat >>"$TARGET_HOME/.bashrc" <<'EOF'

# >>> pynq-vm xilinx env >>>
if [ -f "$HOME/.config/pynq-vm/xilinx-env.sh" ]; then
  . "$HOME/.config/pynq-vm/xilinx-env.sh"
fi
# <<< pynq-vm xilinx env <<<
EOF
    chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.bashrc"
  fi
else
  echo "    (xilinx-env.sh no encontrado junto a este script; se omite)"
fi

echo "==> Habilitando y reiniciando xrdp..."
systemctl enable xrdp >/dev/null
systemctl restart xrdp

if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
  echo "==> Abriendo 3389/tcp en ufw..."
  ufw allow 3389/tcp >/dev/null
fi

echo
echo "==> Estado del servicio:"
systemctl --no-pager --full status xrdp | head -n 12 || true
echo
echo "==> Puerto en escucha:"
ss -ltnp 2>/dev/null | grep ':3389' || echo "    (xrdp aún no escucha; revisa /var/log/xrdp.log)"
echo
cat <<EOF
Listo. Desde Fedora abre el escritorio con:
  ./connect.sh

Usuario RDP: $TARGET_USER
Contraseña:  la misma de la VM (autenticación PAM).
Logs si algo falla: /var/log/xrdp.log y /var/log/xrdp-sesman.log
EOF
