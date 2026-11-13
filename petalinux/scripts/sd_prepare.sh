#!/usr/bin/env bash
# ==============================================================================
# Script de preparación y particionamiento de tarjeta microSD para Arty Z7-20
# Nivel de verificación: SOLO GENERADO (NO EJECUTADO POR SEGURIDAD DE BLOQUE)
#
# ADVERTENCIA: Este script formatea particiones. Verifique cuidadosamente el
# dispositivo (/dev/sdX). Nunca lo ejecute sobre el disco del sistema.
#
# Estructura creada (la que espera el FSBL/U-Boot de Zynq):
#   p1: FAT32 512 MB, boot  -> BOOT.BIN + image.ub + boot.scr
#   p2: ext4 resto         -> rootfs de PetaLinux
# ==============================================================================
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Uso: $0 <dispositivo_sd_ejemplo_/dev/sdb> <ruta_proyecto_petalinux>"
    echo "Ejemplo: sudo $0 /dev/sdX ./arty_z7_20"
    exit 1
fi

DEVICE="$1"
PETALINUX_DIR="$2"
IMAGES_DIR="$PETALINUX_DIR/images/linux"

# Validar que el dispositivo no sea el disco del sistema
if [[ "$DEVICE" =~ ^/dev/(sda|nvme0n1|mmcblk0)$ ]]; then
    echo "ERROR CRÍTICO: Se deniega el particionamiento sobre el disco principal del sistema ($DEVICE)!"
    exit 1
fi

for f in BOOT.BIN image.ub boot.scr rootfs.tar.gz; do
    if [ ! -f "$IMAGES_DIR/$f" ]; then
        echo "ERROR: falta $IMAGES_DIR/$f."
        echo "       Ejecuta build_project.sh y package_boot.sh antes de preparar la SD."
        exit 1
    fi
done

echo "======================================================================="
echo "PREPARACIÓN DE TARJETA MICROSD PARA ARTY Z7-20"
echo "Dispositivo de destino: $DEVICE"
echo "Directorio de imágenes: $IMAGES_DIR"
echo "======================================================================="

# Crear tabla de particiones MBR
echo "==> [1/5] Creando tabla de particiones en $DEVICE..."
parted -s "$DEVICE" mklabel msdos

# Partición 1: 512 MB, FAT32, bandera boot
echo "==> [2/5] Creando partición 1 (FAT32, 512 MB, BOOT)..."
parted -s "$DEVICE" mkpart primary fat32 1MiB 513MiB
parted -s "$DEVICE" set 1 boot on

# Partición 2: ext4, resto del espacio
echo "==> [3/5] Creando partición 2 (ext4, ROOTFS)..."
parted -s "$DEVICE" mkpart primary ext4 513MiB 100%

# Formatear particiones (soporta /dev/sdX y /dev/mmcblkX)
PART1="${DEVICE}1"
PART2="${DEVICE}2"
if [[ "$DEVICE" =~ [0-9]$ ]]; then
    PART1="${DEVICE}p1"
    PART2="${DEVICE}p2"
fi

echo "==> [4/5] Formateando particiones..."
mkfs.vfat -F 32 -n "BOOT" "$PART1"
mkfs.ext4 -F -L "rootfs" "$PART2"

# Montaje temporal y copia de archivos
MOUNT_BOOT="$(mktemp -d /tmp/arty_boot.XXXXXX)"
MOUNT_ROOT="$(mktemp -d /tmp/arty_root.XXXXXX)"
cleanup() {
    mountpoint -q "$MOUNT_BOOT" && umount "$MOUNT_BOOT" || true
    mountpoint -q "$MOUNT_ROOT" && umount "$MOUNT_ROOT" || true
    rmdir "$MOUNT_BOOT" "$MOUNT_ROOT" 2>/dev/null || true
}
trap cleanup EXIT

mount "$PART1" "$MOUNT_BOOT"
mount "$PART2" "$MOUNT_ROOT"

echo "==> [5/5] Copiando archivos de arranque y extrayendo rootfs..."
cp "$IMAGES_DIR/BOOT.BIN" "$MOUNT_BOOT/"
cp "$IMAGES_DIR/image.ub" "$MOUNT_BOOT/"
cp "$IMAGES_DIR/boot.scr" "$MOUNT_BOOT/"

tar -xf "$IMAGES_DIR/rootfs.tar.gz" -C "$MOUNT_ROOT/"

# Copiar la app Linux ya cross-compilada, si existe, para no depender de scp.
APP_BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/app/fsm_demo_arm"
if [ -f "$APP_BIN" ]; then
    echo "    Copiando fsm_demo_arm a /home/root/ de la rootfs..."
    install -D -m 755 "$APP_BIN" "$MOUNT_ROOT/home/root/fsm_demo_arm"
fi

sync
echo "==> Tarjeta microSD preparada y lista para arrancar la Arty Z7-20."
echo "    Recuerda poner el jumper de boot mode en SD y la UART a 115200 8N1."
