#!/bin/bash

# ================================================================
# kernel.sh — Download dan kompilasi Linux Kernel 6.1.1
# Output: osboot/bzImage
# ================================================================

set -e  # Hentikan script jika ada error

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
OSBOOT_DIR="$BASE_DIR/osboot"
KERNEL_VERSION="6.1.1"
KERNEL_TAR="linux-${KERNEL_VERSION}.tar.xz"
KERNEL_URL="https://cdn.kernel.org/pub/linux/kernel/v6.x/${KERNEL_TAR}"
KERNEL_DIR="$BASE_DIR/linux-${KERNEL_VERSION}"

echo "==> [1/5] Membuat direktori osboot..."
mkdir -p "$OSBOOT_DIR"

echo "==> [2/5] Download kernel Linux ${KERNEL_VERSION}..."
cd "$BASE_DIR"
if [ ! -f "$KERNEL_TAR" ]; then
    wget "$KERNEL_URL" || wget "https://mirrors.edge.kernel.org/pub/linux/kernel/v6.x/${KERNEL_TAR}"
else
    echo "     File $KERNEL_TAR sudah ada, skip download."
fi

echo "==> [3/5] Ekstrak kernel..."
if [ ! -d "$KERNEL_DIR" ]; then
    tar -xvf "$KERNEL_TAR"
else
    echo "     Direktori $KERNEL_DIR sudah ada, skip ekstrak."
fi

echo "==> [4/5] Konfigurasi kernel..."
cd "$KERNEL_DIR"

# Salin .config dari soal_1 jika ada dan tidak kosong
if [ -s "$BASE_DIR/.config" ]; then
    echo "     Menggunakan .config dari direktori soal_1..."
    cp "$BASE_DIR/.config" .config
    make olddefconfig
else
    echo "     Membuat konfigurasi minimal..."
    make tinyconfig

    # Aktifkan fitur-fitur wajib menggunakan script
    # General Setup
    ./scripts/config --enable CONFIG_PRINTK
    ./scripts/config --enable CONFIG_FUTEX
    ./scripts/config --enable CONFIG_BLK_DEV_INITRD
    ./scripts/config --enable CONFIG_CGROUPS

    # 64-bit
    ./scripts/config --enable CONFIG_64BIT

    # Block layer
    ./scripts/config --enable CONFIG_BLOCK
    ./scripts/config --enable CONFIG_MSDOS_PARTITION

    # Character devices
    ./scripts/config --enable CONFIG_TTY
    ./scripts/config --enable CONFIG_VIRTIO_CONSOLE
    ./scripts/config --enable CONFIG_DEVMEM

    # Network
    ./scripts/config --enable CONFIG_NET
    ./scripts/config --enable CONFIG_INET
    ./scripts/config --enable CONFIG_UNIX
    ./scripts/config --enable CONFIG_VIRTIO_NET

    # Block devices
    ./scripts/config --enable CONFIG_VIRTIO_BLK
    ./scripts/config --enable CONFIG_BLK_DEV_LOOP
    ./scripts/config --enable CONFIG_BLK_DEV_RAM
    ./scripts/config --enable CONFIG_VIRTIO
    ./scripts/config --enable CONFIG_VIRTIO_PCI

    # Generic Driver Options
    ./scripts/config --enable CONFIG_DEVTMPFS
    ./scripts/config --enable CONFIG_DEVTMPFS_MOUNT

    # Executable formats
    ./scripts/config --enable CONFIG_BINFMT_ELF
    ./scripts/config --enable CONFIG_BINFMT_SCRIPT

    # File systems
    ./scripts/config --enable CONFIG_FUSE_FS
    ./scripts/config --enable CONFIG_EXT3_FS
    ./scripts/config --enable CONFIG_EXT4_FS
    ./scripts/config --enable CONFIG_EXT2_FS
    ./scripts/config --enable CONFIG_VIRTIO_FS
    ./scripts/config --enable CONFIG_AUTOFS_FS
    ./scripts/config --enable CONFIG_PROC_FS
    ./scripts/config --enable CONFIG_SYSCTL
    ./scripts/config --enable CONFIG_SYSFS

    make olddefconfig
fi

echo "==> [5/5] Kompilasi kernel (ini bisa memakan waktu 15-60 menit)..."
make -j$(nproc)

echo "==> Menyalin bzImage ke osboot/..."
cp arch/x86/boot/bzImage "$OSBOOT_DIR/bzImage"

# Simpan .config hasil build ke direktori soal_1
cp .config "$BASE_DIR/.config"

echo ""
echo "=============================="
echo " Kernel berhasil dikompilasi!"
echo " Output: $OSBOOT_DIR/bzImage"
echo " Ukuran: $(ls -lh "$OSBOOT_DIR/bzImage" | awk '{print $5}')"
echo "=============================="

