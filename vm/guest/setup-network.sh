#!/usr/bin/env bash
# Hace persistente la red de la VM Ubuntu 22.04.
#
# Problema típico: el netplan de la imagen apunta a un nombre de interfaz
# concreto (por ejemplo enp0s2), pero al cambiar la configuración de QEMU la
# NIC aparece como enp0s1. Entonces systemd-networkd la deja sin configurar,
# la interfaz queda DOWN y no hay DHCP ni SSH.
#
# Solución: desactivar la configuración de red de cloud-init y usar una regla
# que case con cualquier interfaz "en*".
#
# Uso (dentro de la VM):
#   sudo bash setup-network.sh
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ejecútalo con sudo: sudo bash setup-network.sh" >&2
  exit 1
fi

NETPLAN=/etc/netplan/50-cloud-init.yaml
CLOUD_CFG=/etc/cloud/cloud.cfg.d/99-pynq-vm-disable-network-config.cfg

echo "==> Desactivando la configuración de red de cloud-init..."
mkdir -p /etc/cloud/cloud.cfg.d
cat >"$CLOUD_CFG" <<'EOF'
network: {config: disabled}
EOF
chmod 644 "$CLOUD_CFG"

if [ -f "$NETPLAN" ] && ! grep -q "pynq-vm" "$NETPLAN"; then
  backup="$NETPLAN.bak.$(date +%Y%m%d%H%M%S)"
  cp -a "$NETPLAN" "$backup"
  echo "    Copia de seguridad: $backup"
fi

echo "==> Escribiendo netplan compatible con enp0s1/enp0s2/..."
cat >"$NETPLAN" <<'EOF'
# pynq-vm: DHCP en cualquier interfaz ethernet "en*".
# Así el nombre no importa si QEMU cambia la ranura PCI.
network:
  version: 2
  ethernets:
    pynq-net:
      match:
        name: "en*"
      dhcp4: true
      dhcp6: false
      optional: true
EOF
chmod 600 "$NETPLAN"

echo "==> Aplicando netplan..."
netplan apply
sleep 2

echo "==> Interfaces con IPv4:"
ip -4 addr show
echo
echo "==> Ruta por defecto:"
ip route | head -n 5
