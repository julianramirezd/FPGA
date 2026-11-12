#!/usr/bin/env bash
# ==============================================================================
# Script de preparación y particionamiento de tarjeta microSD para PYNQ-Z2
# Nivel de verificación: SOLO GENERADO (NO EJECUTADO POR SEGURIDAD DE BLOQUE)
# ADVERTENCIA: Este script formatea particiones. Verifique cuidadosamente el dispositivo (/dev/sdX).
# ==============================================================================
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Uso: $0 <dispositivo_sd_ejemplo_/dev/sdb> <ruta_proyecto_petalinux>"
    echo "Ejemplo: sudo $0 /dev/sdX ./pynq_z1"
    exit 1
fi

DEVICE="$1"
PETALINUX_DIR="$2"
IMAGES_DIR="$PETALINUX_DIR/images/linux"

# Validar que el dispositivo no sea el disco del sistema
if [[ "$DEVICE" =~ ^/dev/(sda|nvme0n1)$ ]]; then
    echo "ERROR CRÍTICO: Se deniega el particionamiento sobre el disco principal del sistema ($DEVICE)!"
    exit 1
fi

echo "======================================================================="
echo "PREPARACIÓN DE TARJETA MICROSD PARA PYNQ-Z2"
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

# Formatear particiones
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
MOUNT_BOOT="/tmp/pynq_boot_mount"
MOUNT_ROOT="/tmp/pynq_root_mount"

mkdir -p "$MOUNT_BOOT" "$MOUNT_ROOT"
mount "$PART1" "$MOUNT_BOOT"
mount "$PART2" "$MOUNT_ROOT"

echo "==> [5/5] Copiando archivos de arranque y extrayendo rootfs..."
cp "$IMAGES_DIR/BOOT.BIN" "$MOUNT_BOOT/"
cp "$IMAGES_DIR/image.ub" "$MOUNT_BOOT/"
cp "$IMAGES_DIR/boot.scr" "$MOUNT_BOOT/"

tar -xf "$IMAGES_DIR/rootfs.tar.gz" -C "$MOUNT_ROOT/"

sync
umount "$MOUNT_BOOT"
umount "$MOUNT_ROOT"
rmdir "$MOUNT_BOOT" "$MOUNT_ROOT"

echo "==> Tarjeta microSD preparada y lista para arrancar la PYNQ-Z2."
