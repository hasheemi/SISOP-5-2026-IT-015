#!/bin/bash

# ================================================================
# backup.sh — Backup semua hasil build ke ZIP
# Output: osboot/farewell_backup_[DDMMYYYY-HHMMSS].zip
# Format: farewell_backup_[DDMMYYYY-HHMMSS].zip
# ================================================================

set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
OSBOOT_DIR="$BASE_DIR/osboot"

# Format tanggal sesuai spesifikasi: DDMMYYYY-HHMMSS
TIMESTAMP=$(date +"%d%m%Y-%H%M%S")
BACKUP_NAME="farewell_backup_${TIMESTAMP}.zip"
BACKUP_PATH="$OSBOOT_DIR/$BACKUP_NAME"

echo "==> Memeriksa file yang akan di-backup..."

FILES_TO_BACKUP=()
FOUND=0

for f in bzImage single.gz multi.gz farewell.iso; do
    if [ -f "$OSBOOT_DIR/$f" ]; then
        FILES_TO_BACKUP+=("$f")
        echo "     [OK] $f ditemukan"
        FOUND=1
    else
        echo "     [--] $f tidak ditemukan, skip"
    fi
done

if [ $FOUND -eq 0 ]; then
    echo "[ERROR] Tidak ada file untuk di-backup. Jalankan script build terlebih dahulu."
    exit 1
fi

echo ""
echo "==> Membuat backup: $BACKUP_NAME ..."
cd "$OSBOOT_DIR"
zip "$BACKUP_NAME" "${FILES_TO_BACKUP[@]}"

echo "==> Menghapus file asli yang sudah di-backup..."
for f in "${FILES_TO_BACKUP[@]}"; do
    rm -f "$f"
    echo "     Dihapus: $f"
done

echo ""
echo "=================================="
echo " Backup selesai!"
echo " Output: $BACKUP_PATH"
echo " Ukuran: $(ls -lh "$BACKUP_PATH" | awk '{print $5}')"
echo "=================================="

