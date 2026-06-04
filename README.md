# Praktikum Sistem Operasi Modul 5

### Soal 1

#### Penjelasan

Pada soal pertama, kita diberikan tuga untuk membuat sistem operasi berbasis kernel linux dengan ketentuan yaitu ada versi single user dan versi multi user. Didalam OS nya beberapa fitur minimal yaitu fitur command linux biasa, kemudian kemampuan untuk connect ke jaringan melalui command `ping` dan `wget`. Setelah terkoneksi ke internet, fitur selanjutnya yaitu package manager wrapper `apt` yang diberi nama `party`. 


Langkah pertama yaitu mengkompilasi kernel linux, dimulai dengan mendownload file `tar.gz` nya kemudian di unzip, selanjutnya untuk memudahkan menjalankan kumpulan command dan config maka dibuat `kernel.sh` yang berisi perintah untuk mengkompilasi kernel linux dengan konfigurasi minimal namun sudah bisa menjalankan fitur-fitur yang dibutuhkan. Hasil akhir kompilasi disimpan dalam file `bzImage` yang kemudian ditempatkan di direktori `/osboot`. 



**Compile Kernel (kernel.sh)**

`kernel.sh` bertugas men-download source code Linux Kernel versi 6.1.1 dari kernel.org, lalu mengkompilasinya. Kalau file tar-nya sudah ada di direktori, script cerdas skip download dan langsung ke tahap berikutnya. Konfigurasi kernel dibaca dari file `.config` yang ada di direktori soal — kalau file itu ada dan tidak kosong, dipakai langsung via `make olddefconfig`. Kalau tidak ada, script membuat konfigurasi minimal dari `make tinyconfig` lalu mengaktifkan fitur-fitur yang memang dibutuhkan satu per satu lewat `./scripts/config --enable`, seperti `CONFIG_NET`, `CONFIG_DEVTMPFS`, `CONFIG_BLK_DEV_INITRD`, dan lain-lain. Hasil akhir kompilasi disalin ke `osboot/bzImage`. 

```bash
#!/bin/bash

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

    # dan config lainnya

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


```
**Filesystem Single-User (single.sh)**

Setelah kernel dibuat maka diperlukan filesystemnya, yaitu membuat filesystem single user dan multi user, untuk membuat filesystem ini digunakan script `single.sh` dan `multi.sh`. inti dari file ini adlaah kita menyiapkan seluruh  isi dari OS nya, membangun initramfs yang berisi seluruh binary yang dibutuhkan. mengcopy binary dari host, mensetting internet melalui resolv.conf, dan juga dibagian sini lah pembuatan package manager `party` dilakukan.


```bash
for lib in \
    /usr/lib/x86_64-linux-gnu/libnss_dns.so.2 \
    /usr/lib/x86_64-linux-gnu/libnss_files.so.2 \
    /lib/x86_64-linux-gnu/libnss_dns.so.2 \
    /lib/x86_64-linux-gnu/libnss_files.so.2 \
    /lib/x86_64-linux-gnu/libnss_compat.so.2
do
    if [ -f "$lib" ]; then
        sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
        sudo cp -L "$lib" "$BUILD_DIR$(dirname "$lib")/"
    fi
done

[ -f /lib/x86_64-linux-gnu/libresolv.so.2 ] && {
    sudo mkdir -p "$BUILD_DIR/lib/x86_64-linux-gnu"
    sudo cp -L /lib/x86_64-linux-gnu/libresolv.so.2 "$BUILD_DIR/lib/x86_64-linux-gnu/"
}

for lib in /lib/x86_64-linux-gnu/libcrypto.so* /lib/x86_64-linux-gnu/libssl.so*; do
    [ -f "$lib" ] || continue
    sudo mkdir -p "$BUILD_DIR/lib/x86_64-linux-gnu"
    sudo cp -L "$lib" "$BUILD_DIR/lib/x86_64-linux-gnu/" 2>/dev/null || true
done

echo "==> [5c/10] Menyalin GNU wget dan curl..."

if command -v wget >/dev/null 2>&1 && [ "$(readlink -f $(command -v wget) 2>/dev/null)" != "/usr/bin/busybox" ]; then
    WGET_PATH=$(command -v wget)
    copy_full_with_deps "$WGET_PATH" "$BUILD_DIR/usr/bin"
    sudo ln -sf /usr/bin/wget "$BUILD_DIR/bin/wget" 2>/dev/null || true
    echo "   Copied GNU wget"
else
    sudo ln -sf /bin/busybox "$BUILD_DIR/bin/wget" 2>/dev/null || true
    echo "   Using busybox wget"
fi

if command -v curl >/dev/null 2>&1; then
    CURL_PATH=$(command -v curl)
    copy_full_with_deps "$CURL_PATH" "$BUILD_DIR/usr/bin"
    sudo ln -sf /usr/bin/curl "$BUILD_DIR/bin/curl" 2>/dev/null || true
    echo "   Copied curl"
fi


```


**Filesystem Multi-User (multi.sh)**

`multi.sh` merupkan pengembangan dari `single.sh`  ditambah sistem login berbasis `/etc/passwd`, `/etc/shadow`, dan `/etc/group`. Ada lima akun: `root`, `henn`, `hann`, `viii`, dan `kids` masing-masing memiliki role access folder yang berbeda, juga dengan password yang di-hash menggunakan `openssl passwd -6` (SHA-512). Init script-nya tidak langsung masuk ke shell seperti single-user melainkan menjalankan `login` dalam loop,`multi.sh` pada dasarnya adalah superset dari `single.sh` dengan tambahan manajemen akun dan home directory per user.

```bash
echo "==> [2/10] Membuat struktur direktori..."
sudo mkdir -p "$BUILD_DIR"/{bin,dev,dev/pts,proc,sys,etc,tmp,root,usr/bin,usr/sbin,usr/lib,lib,lib64,sbin,var/log,usr/lib/x86_64-linux-gnu,etc/ssl/certs,usr/local/bin,usr/share/dpkg,usr/lib/apt,usr/lib/apt/methods,usr/lib/dpkg,var/lib/dpkg,var/lib/dpkg/info,var/lib/dpkg/updates,var/lib/dpkg/triggers,var/cache/apt/archives/partial,var/lib/apt/lists/partial,etc/apt/apt.conf.d,etc/apt/sources.list.d,etc/apt/trusted.gpg.d,etc/apt/preferences.d,etc/ssl,usr/share/keyrings,usr/share/gnupg,etc/dpkg/dpkg.cfg.d}
sudo mkdir -p "$BUILD_DIR"/home/{henn,hann,viii,kids}
sudo chmod 1777 "$BUILD_DIR/tmp"
sudo chmod 700  "$BUILD_DIR/root"

# dpkg status dan available
sudo touch "$BUILD_DIR/var/lib/dpkg/status"
sudo touch "$BUILD_DIR/var/lib/dpkg/available"
sudo chmod 644 "$BUILD_DIR/var/lib/dpkg/status"
sudo chmod 644 "$BUILD_DIR/var/lib/dpkg/available"

echo "==> [3/10] Membuat file passwd, group, shadow (multi-user)..."

sudo tee "$BUILD_DIR/etc/passwd" > /dev/null <<'EOF'
root:x:0:0:root:/root:/bin/sh
henn:x:1001:1001:henn:/home/henn:/bin/sh
hann:x:1002:1002:hann:/home/hann:/bin/sh
viii:x:1003:1003:viii:/home/viii:/bin/sh
kids:x:1004:1004:kids:/home/kids:/bin/sh
EOF

sudo tee "$BUILD_DIR/etc/group" > /dev/null <<'EOF'
root:x:0:root
henn:x:1001:henn
hann:x:1002:hann
viii:x:1003:viii
kids:x:1004:kids
users:x:100:henn,hann,viii,kids
tty:x:5:root
EOF

# Password hash
HASH_ROOT=$(openssl passwd -6 root123)
HASH_HENN=$(openssl passwd -6 henn123)
HASH_HANN=$(openssl passwd -6 hann123)
HASH_VIII=$(openssl passwd -6 viii123)
HASH_KIDS=$(openssl passwd -6 kids123)

sudo tee "$BUILD_DIR/etc/shadow" > /dev/null << EOF
root:${HASH_ROOT}:19000:0:99999:7:::
henn:${HASH_HENN}:19000:0:99999:7:::
hann:${HASH_HANN}:19000:0:99999:7:::
viii:${HASH_VIII}:19000:0:99999:7:::
kids:${HASH_KIDS}:19000:0:99999:7:::
EOF

sudo chmod 644 "$BUILD_DIR/etc/passwd"
sudo chmod 644 "$BUILD_DIR/etc/group"
sudo chmod 600 "$BUILD_DIR/etc/shadow"

```

---

**Package Manager (party)**

Party disini sebagai package manager hanya wrapping ke sistem `apt-get` yang sudah memiliki banyak package, tentu saja harus menyelesaikan fitur koneksi ke internet terlebih dahulu. kemudian dibuat kedalam file /bin/party agar bisa diakses melalui terminal

```bash
sudo tee "$BUILD_DIR/bin/party" > /dev/null << 'PARTYEOF'
#!/bin/sh
# party — Farewell Party OS Package Manager

PARTY_BANNER="
 ____            _
|  _ \ __ _ _ __| |_ _   _
| |_) / _\` | '__| __| | | |
|  __/ (_| | |  | |_| |_| |
|_|   \__,_|_|   \__|\__, |
                      |___/  Package Manager v1.0
"

export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin
export LD_LIBRARY_PATH=/lib:/lib/x86_64-linux-gnu:/usr/lib:/usr/lib/x86_64-linux-gnu
export DEBIAN_FRONTEND=noninteractive
export APT_SANDBOX_USER=root

nuke_locks() {
    rm -f /var/lib/dpkg/lock          2>/dev/null
    rm -f /var/lib/dpkg/lock-frontend 2>/dev/null
    rm -f /var/lib/apt/lists/lock     2>/dev/null
    rm -f /var/cache/apt/archives/lock 2>/dev/null
    mkdir -p /var/lib/dpkg/{info,updates,triggers}

    #anyar
    mkdir -p /var/lib/dpkg/info
    mkdir -p /var/lib/dpkg/updates
    mkdir -p /var/lib/dpkg/triggers
    mkdir -p /etc/alternatives
    mkdir -p /var/lib/dpkg/alternatives

    mkdir -p /var/lib/apt/lists/partial
    mkdir -p /var/cache/apt/archives/partial
    [ -f /var/lib/dpkg/status ]    || touch /var/lib/dpkg/status
    [ -f /var/lib/dpkg/available ] || touch /var/lib/dpkg/available
    chmod 644 /var/lib/dpkg/status 2>/dev/null
    chmod 644 /var/lib/dpkg/available 2>/dev/null
}

ensure_dns() {
    printf 'nameserver 10.0.2.3\n' > /etc/resolv.conf
}

ensure_dpkg_cfg() {
    mkdir -p /etc/dpkg/dpkg.cfg.d
    cat > /etc/dpkg/dpkg.cfg.d/farewell << 'DPKGCFG'
force-unsafe-io
no-triggers
DPKGCFG
}

ensure_cputable() {
    if [ ! -f /usr/share/dpkg/cputable ]; then
        mkdir -p /usr/share/dpkg
        cat > /usr/share/dpkg/cputable << 'CPUTABLE'
# <cpu>                <alias>
amd64           x86-64
x86_64          x86-64
i386            i686
arm64           aarch64
CPUTABLE
    fi
    if [ ! -f /usr/share/dpkg/tupletable ]; then
        cat > /usr/share/dpkg/tupletable << 'TUPLEEOF'
# <builtin>      <tuple>
linux-gnu       x86_64-linux-gnu
linux-gnu       i686-linux-gnu
TUPLEEOF
    fi
    if [ ! -f /usr/share/dpkg/abitable ]; then
        cat > /usr/share/dpkg/abitable << 'ABITABLE'
# <abi>  <builtin>
base    base
gnu     gnu
gnueabi gnueabi
gnueabihf gnueabihf
ABITABLE
    fi
}

APT_OPTS="-o Debug::NoLocking=1 -o APT::Sandbox::User=root --allow-unauthenticated"

show_help() {
    echo "$PARTY_BANNER"
    echo "Usage: party <command> [options]"
    echo ""
    echo "Commands:"
    echo "  install <pkg>...    Install package(s)"
    echo "  remove  <pkg>...    Remove package(s)"
    echo "  update              Update package lists"
    echo "  upgrade             Upgrade all packages"
    echo "  search  <query>     Search for packages"
    echo "  list [pattern]      List installed packages"
    echo "  info    <pkg>       Show package details"
    echo "  clean               Clean apt cache"
    echo "  fix-locks           Fix dpkg/apt lock files"
    echo "  help                Show this help"
    echo ""
    echo "Contoh:"
    echo "  party update"
    echo "  party install tree"
    echo "  party install figlet"
    echo "  party search vim"
}

CMD="$1"
shift 2>/dev/null || true

nuke_locks
ensure_dns
ensure_cputable
ensure_dpkg_cfg

case "$CMD" in
    install)
        echo "$PARTY_BANNER"
        echo "[party] Installing: $*"
        nuke_locks
        apt-get $APT_OPTS install -y --no-install-recommends "$@"
        ;;
    remove|uninstall|purge)
        echo "$PARTY_BANNER"
        echo "[party] Removing: $*"
        nuke_locks
        apt-get $APT_OPTS remove -y "$@"
        ;;
    update)
        echo "$PARTY_BANNER"
        echo "[party] Updating package lists..."
        nuke_locks
        apt-get $APT_OPTS update
        ;;
    upgrade)
        echo "$PARTY_BANNER"
        echo "[party] Upgrading packages..."
        nuke_locks
        apt-get $APT_OPTS upgrade -y
        ;;
    search)
        echo "$PARTY_BANNER"
        echo "[party] Searching for: $*"
        apt-cache search "$@"
        ;;
    list)
        echo "$PARTY_BANNER"
        echo "[party] Installed packages:"
        dpkg -l "$@" 2>/dev/null || apt list --installed 2>/dev/null || echo "  (no packages)"
        ;;
    info|show)
        echo "$PARTY_BANNER"
        apt-cache show "$@"
        ;;
    clean)
        echo "$PARTY_BANNER"
        echo "[party] Cleaning cache..."
        apt-get clean
        rm -rf /var/cache/apt/archives/*.deb 2>/dev/null
        echo "Done."
        ;;
    fix-locks)
        echo "$PARTY_BANNER"
        echo "[party] Fixing lock file permissions..."
        nuke_locks
        echo "[party] Done. You can now run other commands."
        ;;
    help|--help|-h|"")
        show_help
        ;;
    *)
        echo "[party] Unknown command: $CMD"
        echo "Use 'party help' for available commands."
        exit 1
        ;;
esac
PARTYEOF

sudo chmod 755 "$BUILD_DIR/bin/party"


```


**ISO Bootable (iso.sh)**
Setelah semua filesystem dan initfram terisi maka sebagai bundle dari single dan multi beserta kernelnya , dibuatlah file .iso seperti kebanyakan os pada umnnya .

`iso.sh` menggabungkan `bzImage`, `single.gz`, dan `multi.gz` menjadi satu file ISO bootable menggunakan `grub-mkrescue`. ISO ini bisa di-boot langsung di QEMU lewat mode `--all` dan akan menampilkan menu GRUB dengan dua pilihan: boot single-user atau multi-user. 

```bash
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

```


**QEMU (qemu.sh)**

`qemu.sh` adalah entry point untuk menjalankan OS yang telah dibuat. qemu adalah sebuah emulator os yang mungkin hanya untuk OS OS jadul yang ringan. setting an runner qemu nya ada tiga mode: `--single`, `--multi`, dan `--all`. Mode single dan multi langsung load kernel + initramfs yang sesuai, sementara mode `--all` boot dari ISO yang sudah memiliki bootselector grub.

```bash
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

sudo qemu-system-x86_64 \
            -smp 2 \
            -m 256 \
            -display curses \
            -vga std \
            -cdrom "$OSBOOT_DIR/farewell.iso" \
            -boot d \
            ${KVM_ACCEL}
        ;;
```

---

**Backup (backup.sh)**

Permintaan soal sebagai langkah backup dibuatkan script otomats `backup.sh` yang mengemas semua hasil build (`bzImage`, `single.gz`, `multi.gz`, `farewell.iso`) ke dalam satu file ZIP dengan nama format `farewell_backup_DDMMYYYY-HHMMSS.zip`.

```bash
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

```

**Tutorial menjalankan program , berurutan**

```bash
# 1. Compile kernel (sekali saja, ~15-60 menit)
./kernel.sh

# 2. Build filesystem
./single.sh
./multi.sh

# 3. Build ISO
./iso.sh

# 4. Jalankan
./qemu.sh --single    # single-user, langsung masuk root shell
./qemu.sh --multi     # multi-user, ada prompt login
./qemu.sh --all       # boot dari ISO, pilih via GRUB

# Di dalam VM, gunakan package manager party
ls
pwd


ping -c 3 1.1.1.1


party update
party install tree
party install figlet
```

---

#### Output

**Akses ke qemu**
![](./assets/dokum_1.png)

**Tampilan awal OS single-ver**
![](./assets/dokum_2.png)


**Testing command basic linux**
![](./assets/dokum_3.png)

**Party Info**
![](./assets/dokum_5.png)

**Testing network**
![](./assets/dokum_4.png)

**Party Update**
![](./assets/dokum_6.png)

**Bootselector**
![](./assets/dokum_7.png)

**Login form multi version**
![](./assets/dokum_8.png)


**Party Install**
![](./assets/dokum_9.png)


#### Kendala
- bad address saat ping domain
- OOM saat install package
- config beda dari modul , harus eksplor
- banyak package bawaan busybox bapuk
- hashing yang tricky


### Soal 2

#### Penjelasan

Soal kedua adalah membuat OS sederhana dari nol — bukan pakai Linux, tapi benar-benar bikin sendiri dari bootloader sampai mini shell. Ada tiga file utama: `bootloader.asm` (sektor boot), `kernel.asm` (low-level entry + fungsi I/O), dan `kernel.c` (logic shell dan semua command). Dijalankan di Bochs via disk image floppy.

Karena ini bare-metal 16-bit real mode, tidak ada stdlib sama sekali — `printf`, `malloc`, ataupun fungsi c seperti pada praktikum atp atau strukdat biasanya
---

**Bootloader (bootloader.asm)**

Bootloader adalah 512 byte pertama yang dimuat BIOS ke alamat `0x7C00`. Tugasnya satu: membaca sektor 2 sampai 16 dari floppy disk ke memori di `0x1000:0000`, lalu loncat ke sana untuk menjalankan kernel. BIOS interrupt `int 0x13` dipakai untuk baca disk. Kalau baca disk gagal, bootloader cetak `DISK ERROR` ke layar dan hang. Dua byte terakhir harus `0xAA55` sebagai tanda bahwa ini sektor boot yang valid.

```asm
bits 16
org 0x7C00

jmp start
nop

KERNEL_SEGMENT equ 0x1000
KERNEL_SECTORS equ 15

start:

    cli

    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00

    sti

    ; load kernel into 0x1000:0000

    mov ax, KERNEL_SEGMENT
    mov es, ax

    xor bx, bx

    mov ah, 0x02
    mov al, KERNEL_SECTORS
    mov ch, 0x00
    mov cl, 0x02
    mov dh, 0x00

    ; IMPORTANT:
    ; BIOS already gives boot drive in DL
    ; DO NOT overwrite DL

    int 0x13

    jc disk_error

    cli

    ; kernel segments

    mov ax, KERNEL_SEGMENT
    mov ds, ax
    mov es, ax

    ; safe stack

    mov ax, 0x9000
    mov ss, ax

    mov sp, 0xFFFF
    mov bp, 0xFFFF

    sti

    ; TRUE FAR JMP

    push word KERNEL_SEGMENT
    push word 0x0000
    retf

disk_error:

    mov si, msg

.print:

    lodsb
    or al, al
    jz $

    mov ah, 0x0E
    mov bh, 0x00
    int 0x10

    jmp .print

msg db 'DISK ERROR',0

times 510-($-$$) db 0
dw 0xAA55

---

**Assembly Entry Point dan I/O (kernel.asm)**

`kernel.asm` adalah jembatan antara bootloader dan kode C. Ada tiga fungsi di sini: `_start` sebagai entry point yang setup segment registers lalu memanggil `_main` dari `kernel.c`, `_putInMemory` untuk menulis satu karakter langsung ke video memory (VGA text mode), dan `_getChar` untuk membaca keystroke dari keyboard via BIOS.

`_putInMemory` dan `_getChar` dideklarasikan sebagai `global` supaya bisa dipanggil dari C. Konvensinya mengikuti calling convention `bcc` (16-bit C compiler) — argumen diambil dari stack via `[bp+4]`, `[bp+6]`, dst.

```asm
_putInMemory:
    push bp
    mov  bp, sp
    push ds
    mov  ax, [bp+4]   ; segment (0xB000 untuk video memory)
    mov  si, [bp+6]   ; offset
    mov  cl, [bp+8]   ; karakter
    mov  ds, ax
    mov  [si], cl     ; tulis langsung ke video memory
    pop  ds
    pop  bp
    ret

_getChar:
    xor  ah, ah       ; AH=0: tunggu keypress
    int  0x16         ; BIOS keyboard interrupt
    xor  ah, ah       ; bersihkan AH, return hanya ASCII di AX
    ret
```

---

**printChar dan printString (kernel.c)**

`printChar` adalah fungsi paling dasar — menulis satu karakter ke video memory VGA text mode. Video memory ada di segment `0xB000`, offset `0x8000`, dan setiap posisi karakter membutuhkan 2 byte: byte pertama untuk karakter ASCII, byte kedua untuk atribut warna. Variabel global `cursor` melacak posisi sekarang (0–1999, untuk layar 80×25), dan `color` menyimpan atribut warna aktif.

`printString` tinggal iterasi karakter satu per satu dan panggil `printChar`, dengan pengecekan khusus untuk `\n` yang dialihkan ke fungsi `newline()`.

```c
void printChar(char c) {
    putInMemory(0xB000, 0x8000 + cursor * 2,     c);
    putInMemory(0xB000, 0x8000 + cursor * 2 + 1, color);
    cursor++;
    /* Wrap: jika sudah mencapai sel ke-2000 (baris 25), reset */
    if (cursor >= 2000) cursor = 0;
}

void clearScreen() {
    int i;
    int old_cursor = cursor;
    cursor = 0;
    for (i = 0; i < 2000; i++) {
        printChar(' ');
    }
    cursor = 0;
}

void printString(char *s) {
    while (*s) {
        if (*s == '\n') {
            newline();
        } else {
            printChar(*s);
        }
        s++;
    }
}
```

**add dan sub (kernel.c)**

`handleAdd` dan `handleSub` adalah handler untuk command `add <a> <b>` dan `sub <a> <b>`. Keduanya pakai fungsi `atoi` yang dibuat sendiri (karena tidak ada stdlib) untuk parse angka dari string argumen, hitung hasilnya, lalu print pakai `intToString` yang juga dibuat sendiri.


```c
void handleAdd(char *args) {
    char *p = skipSpace(args);
    int a = atoi(p);
    while (*p && *p != ' ') p++;   // lewati angka pertama
    b = atoi(skipSpace(p));
    intToString(a + b, buf);
    printString(buf);
    newline();
}

// intToString tanpa operator %
void intToString(int n, char *buf) {
    while (n > 0) {
        tmp[i] = '0' + (n - (n / 10) * 10);  // pengganti n % 10
        n = n / 10;
        i++;
    }
    // balik string...
}
```

---

**fac (kernel.c)**

`handleFac` menghitung faktorial dari angka yang diberikan. Karena sistem ini 16-bit signed integer dengan batas 32767, faktorial di atas 7 sudah overflow (`8! = 40320 > 32767`). Fungsi `factorial` mendeteksi ini dengan cek `result < 0 || result > 32767` di setiap iterasi, dan return `-1` sebagai tanda overflow. Kalau overflow, ditampilkan pesan `"know your limit little bro."`.

```c
int factorial(int n) {
    int result = 1, i;
    if (n < 0)  return -1;
    if (n == 0) return 1;
    for (i = 2; i <= n; i++) {
        result = result * i;
        if (result < 0 || result > 32767) return -1;  // overflow
    }
    return result;
}

void handleFac(char *args) {
    char *p = skipSpace(args);
    int   n = atoi(p);
    int   result;
    char  buf[12];

    result = factorial(n);

    if (result == -1) {
        printString("know your limit little bro.");
        newline();
    } else {
        intToString(result, buf);
        printString(buf);
        newline();
    }
}
```

---

**season (kernel.c)**

`handleSeason` mengubah warna teks terminal sesuai nama musim yang dimasukkan. Warna diimplementasi lewat atribut VGA — byte kedua di tiap sel video memory. Format atributnya `0x[bg][fg]` di mana foreground 4-bit menentukan warna teks. Ada 5 musim: `winter` (cyan `0x03`), `spring` (hijau `0x02`), `summer` (kuning `0x0E`), `fall` (magenta `0x05`), dan `radiant` (merah `0x04`). Setelah command ini, semua teks berikutnya akan menggunakan warna yang baru sampai diganti lagi.

```c
void handleSeason(char *args) {
    char *p = skipSpace(args);

    if (startsWith(p, "winter")) {
        color = 0x03;                           /* cyan  */
        printColored("winter mode", 0x03);
        newline();
    } else if (startsWith(p, "spring")) {
        color = 0x02;                           /* green */
        printColored("spring mode", 0x02);
        newline();
    } else if (startsWith(p, "summer")) {
        color = 0x0E;                           /* yellow */
        printColored("summer mode", 0x0E);
        newline();
    } else if (startsWith(p, "fall")) {
        color = 0x05;                           /* magenta */
        printColored("fall mode", 0x05);
        newline();
    } else if (startsWith(p, "radiant")) {
        color = 0x04;                           /* red */
        printColored("radiant mode", 0x04);
        newline();
    } else {
        printString("unknown season. choices: winter spring summer fall radiant");
        newline();
    }
}
```

---

**triangle (kernel.c)**

`handleTriangle` mencetak segitiga dari karakter `x` sebanyak `n` baris. Baris pertama satu `x`, baris kedua dua `x`, dan seterusnya. Implementasinya dua nested loop biasa — loop luar untuk baris, loop dalam untuk kolom sampai sebanyak nomor baris saat itu.

```c
void handleTriangle(char *args) {
    char *p = skipSpace(args);
    int   n = atoi(p);
    int   row, col;

    for (row = 1; row <= n; row++) {
        for (col = 0; col < row; col++) {
            printChar('x');
        }
        newline();
    }
}
```

---

**Shell loop dan command dispatcher (kernel.c)**

`main()` adalah shell loop utama yang jalan terus-menerus. Tiap iterasi: cetak prompt `>`, baca input via `readString`, lalu dispatch ke handler yang sesuai. Command matching menggunakan `strcmp` untuk command tanpa argumen dan `startsWith` untuk yang ada argumennya. Kalau input tidak cocok dengan command apapun dan bukan enter kosong, tampilkan pesan `"unknown command"`.

```c
void main() {
    char cmd[64];

    clearScreen();

    /* Welcome */
    printColored("Welcome to Assistant's Last Gift", 0x02);
    newline();

    printString("type 'help'");
    newline();
    newline();

    while (1) {
        /* Prompt */
        printColored("> ", 0x02);

        readString(cmd);
        newline();

    
        if (strcmp(cmd, "check")) {
            printColored("ok", 0x02);
            newline();

        } else if (startsWith(cmd, "add ")) {
            handleAdd(cmd + 4);

        } else if (startsWith(cmd, "sub ")) {
            handleSub(cmd + 4);

        } else if (startsWith(cmd, "fac ")) {
            handleFac(cmd + 4);

        } else if (startsWith(cmd, "season ")) {
            handleSeason(cmd + 7);

        } else if (startsWith(cmd, "triangle ")) {
            handleTriangle(cmd + 9);

        } else if (strcmp(cmd, "clear")) {
            clearScreen();

        } else if (strcmp(cmd, "help")) {
            handleHelp();

        } else if (cmd[0] == '\0') {
            /* Enter kosong: tidak lakukan apa-apa */

        } else {
            printString("unknown command. type 'help' for list.");
            newline();
        }
    }
}
```
---

**Cara menjalankan**

```bash
make 
# Build semua
make build

# Jalankan di Bochs
make run

c

add 12 34

sub 76 8

season winter

help

```

#### Output

**Make build dan run**
![](./assets/dokum_10.png)

**Tampilan OS beberapa fungsi (add,sub,season,triangle, fac)**
![](./assets/dokum_11.png)
**Tampilan OS beberapa fungsi (help,clear,check)**
![](./assets/dokum_12.png)

#### Kendala
- kernel assembly sangat sensitive memory alloc
- ada urutan build kernel yang terbalik di file bawaan template
