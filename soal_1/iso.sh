#!/bin/bash

# ================================================================
# iso.sh — Membuat ISO bootable yang bisa load single & multi FS
# Output: osboot/farewell.iso
# ================================================================

set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
OSBOOT_DIR="$BASE_DIR/osboot"
ISO_BUILD="$BASE_DIR/iso_build"

echo "==> Memeriksa file yang dibutuhkan..."

if [ ! -f "$OSBOOT_DIR/bzImage" ]; then
    echo "[ERROR] $OSBOOT_DIR/bzImage tidak ditemukan. Jalankan kernel.sh terlebih dahulu."
    exit 1
fi
if [ ! -f "$OSBOOT_DIR/single.gz" ]; then
    echo "[ERROR] $OSBOOT_DIR/single.gz tidak ditemukan. Jalankan single.sh terlebih dahulu."
    exit 1
fi
if [ ! -f "$OSBOOT_DIR/multi.gz" ]; then
    echo "[ERROR] $OSBOOT_DIR/multi.gz tidak ditemukan. Jalankan multi.sh terlebih dahulu."
    exit 1
fi

echo "==> [1/4] Menyiapkan direktori ISO..."
rm -rf "$ISO_BUILD"
mkdir -p "$ISO_BUILD/boot/grub"

echo "==> [2/4] Menyalin kernel dan filesystem..."
cp "$OSBOOT_DIR/bzImage"    "$ISO_BUILD/boot/"
cp "$OSBOOT_DIR/single.gz"  "$ISO_BUILD/boot/"
cp "$OSBOOT_DIR/multi.gz"   "$ISO_BUILD/boot/"

echo "==> [3/4] Membuat konfigurasi GRUB..."
cat > "$ISO_BUILD/boot/grub/grub.cfg" << 'EOF'
set timeout=10
set default=0

menuentry "Farewell OS - Single User" {
    linux  /boot/bzImage quiet
    initrd /boot/single.gz
}

menuentry "Farewell OS - Multi User" {
    linux  /boot/bzImage quiet
    initrd /boot/multi.gz
}
EOF

echo "==> [4/4] Membuat file ISO dengan grub-mkrescue..."
grub-mkrescue -o "$OSBOOT_DIR/farewell.iso" "$ISO_BUILD"

rm -rf "$ISO_BUILD"

echo ""
echo "=============================="
echo " ISO berhasil dibuat!"
echo " Output: $OSBOOT_DIR/farewell.iso"
echo " Ukuran: $(ls -lh "$OSBOOT_DIR/farewell.iso" | awk '{print $5}')"
echo "=============================="

