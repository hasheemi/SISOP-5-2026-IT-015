#!/bin/bash

# ================================================================
# qemu.sh — Menjalankan OS di QEMU
# Usage:
#   ./qemu.sh --single   Boot single-user dengan network
#   ./qemu.sh --multi    Boot multi-user dengan network
#   ./qemu.sh --all      Boot dari ISO (pilih via GRUB)
# ================================================================

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
OSBOOT_DIR="$BASE_DIR/osboot"

# Deteksi KVM
if [ -w /dev/kvm ]; then
    KVM_ACCEL="-accel kvm"
else
    KVM_ACCEL=""
fi

if [ -z "$1" ]; then
    echo "Usage:"
    echo "  ./qemu.sh --single   Boot single-user filesystem (with network)"
    echo "  ./qemu.sh --multi    Boot multi-user filesystem (with network)"
    echo "  ./qemu.sh --all      Boot dari ISO (pilih single/multi)"
    exit 1
fi

if [ ! -f "$OSBOOT_DIR/bzImage" ]; then
    echo "[ERROR] $OSBOOT_DIR/bzImage tidak ditemukan."
    exit 1
fi

case "$1" in
    --single)
        if [ ! -f "$OSBOOT_DIR/single.gz" ]; then
            echo "[ERROR] single.gz tidak ditemukan. Jalankan single.sh terlebih dahulu."
            exit 1
        fi
        echo "==> Booting Single-User Filesystem dengan Network..."
        echo "==> Network: e1000 (IP: 10.0.2.15, Gateway: 10.0.2.2, DNS: 8.8.8.8)"
        sudo qemu-system-x86_64 \
            -smp 2 \
            -m 512 \
            -display curses \
            -vga std \
            -kernel "$OSBOOT_DIR/bzImage" \
            -initrd "$OSBOOT_DIR/single.gz" \
            -append "console=tty1 quiet" \
            -netdev user,id=n1,net=10.0.2.0/24,dhcpstart=10.0.2.15 \
            -device e1000,netdev=n1 \
            ${KVM_ACCEL}
        ;;

    --multi)
        if [ ! -f "$OSBOOT_DIR/multi.gz" ]; then
            echo "[ERROR] multi.gz tidak ditemukan. Jalankan multi.sh terlebih dahulu."
            exit 1
        fi
        echo "==> Booting Multi-User Filesystem dengan Network..."
        echo "==> Network: e1000 (IP: 10.0.2.15, Gateway: 10.0.2.2, DNS: 8.8.8.8)"
        sudo qemu-system-x86_64 \
            -smp 2 \
            -m 512 \
            -display curses \
            -vga std \
            -kernel "$OSBOOT_DIR/bzImage" \
            -initrd "$OSBOOT_DIR/multi.gz" \
            -append "console=tty1 quiet" \
            -netdev user,id=n1,net=10.0.2.0/24,dhcpstart=10.0.2.15 \
            -device e1000,netdev=n1 \
            ${KVM_ACCEL}
        ;;

    --all)
        if [ ! -f "$OSBOOT_DIR/farewell.iso" ]; then
            echo "[ERROR] farewell.iso tidak ditemukan. Jalankan iso.sh terlebih dahulu."
            exit 1
        fi
        echo "==> Booting dari ISO (pilih single/multi di menu GRUB)..."
        sudo qemu-system-x86_64 \
            -smp 2 \
            -m 256 \
            -display curses \
            -vga std \
            -cdrom "$OSBOOT_DIR/farewell.iso" \
            -boot d \
            ${KVM_ACCEL}
        ;;

    *)
        echo "[ERROR] Argumen tidak dikenal: $1"
        echo "Gunakan: --single | --multi | --all"
        exit 1
        ;;
esac
