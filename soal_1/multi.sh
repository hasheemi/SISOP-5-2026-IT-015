#!/bin/bash

# ================================================================
# multi.sh — Membuat multi-user root filesystem dengan network
# Fix: DNS resolution + HTTPS/TLS support + Party package manager
# Fix: dpkg warning 'ldconfig' not found
# Fitur: Multi-user (root, henn, hann, viii, kids)
#        Network untuk SEMUA user (ping, wget, curl ke domain)
#        Package manager PARTY hanya untuk ROOT
# Output: osboot/multi.gz
# ================================================================

set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
OSBOOT_DIR="$BASE_DIR/osboot"
BUILD_DIR="$BASE_DIR/multi_build"

echo "==> [1/10] Membersihkan build directory sebelumnya..."
sudo rm -rf "$BUILD_DIR"
sudo rm -f "$OSBOOT_DIR/multi.gz"
mkdir -p "$OSBOOT_DIR"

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

echo "==> [4/10] Menyalin device files dan BusyBox..."

sudo mknod -m 666 "$BUILD_DIR/dev/null"    c 1 3 2>/dev/null || true
sudo mknod -m 666 "$BUILD_DIR/dev/zero"    c 1 5 2>/dev/null || true
sudo mknod -m 666 "$BUILD_DIR/dev/random"  c 1 8 2>/dev/null || true
sudo mknod -m 666 "$BUILD_DIR/dev/urandom" c 1 9 2>/dev/null || true
sudo mknod -m 666 "$BUILD_DIR/dev/tty"     c 5 0 2>/dev/null || true
sudo mknod -m 600 "$BUILD_DIR/dev/console" c 5 1 2>/dev/null || true
sudo mknod -m 666 "$BUILD_DIR/dev/tty0"    c 4 0 2>/dev/null || true
sudo mknod -m 666 "$BUILD_DIR/dev/tty1"    c 4 1 2>/dev/null || true

if [ -f /usr/bin/busybox ]; then
    sudo cp /usr/bin/busybox "$BUILD_DIR/bin/busybox"
    sudo chmod 755 "$BUILD_DIR/bin/busybox"
else
    echo "ERROR: BusyBox not found!"
    exit 1
fi

sudo tee "$BUILD_DIR/etc/motd" > /dev/null << 'MOTDEOF'

___________                                  .__  .__   
\_   _____/____ _______   ______  _  __ ____ |  | |  |  
 |    __) \__  \\_  __ \_/ __ \ \/ \/ // __ \|  | |  |  
 |     \   / __ \|  | \/\  ___/\     /\  ___/|  |_|  |__
 \___  /  (____  /__|    \___  >\/\_/  \___  >____/____/
     \/        \/            \/            \/           
__________                __          
\______   \_____ ________/  |_ ___.__.
 |     ___/\__  \\_  __ \   __<   |  |
 |    |     / __ \|  | \/|  |  \___  |
 |____|    (____  /__|   |__|  / ____|
                \/             \/     

MOTDEOF

# Install semua applets busybox
cd "$BUILD_DIR/bin"
sudo chroot "$BUILD_DIR" /bin/busybox --install -s /bin 2>/dev/null || {
    for cmd in $(sudo $BUILD_DIR/bin/busybox --list); do
        sudo ln -sf /bin/busybox "$BUILD_DIR/bin/$cmd"
    done
}
cd "$BASE_DIR"

# Install network applets
for cmd in ip ping udhcpc route ifconfig nslookup hostname wget dig; do
    sudo ln -sf /bin/busybox "$BUILD_DIR/bin/$cmd" 2>/dev/null || true
done

# Set SUID untuk login, su, dan network commands (agar semua user bisa network)
sudo chmod 4755 "$BUILD_DIR/bin/su" 2>/dev/null || true
sudo chmod 4755 "$BUILD_DIR/bin/login" 2>/dev/null || true
sudo ln -sf /bin/busybox "$BUILD_DIR/sbin/getty" 2>/dev/null || true

# SUID untuk ping (agar non-root bisa ping)
sudo chmod 4755 "$BUILD_DIR/bin/ping" 2>/dev/null || true

# ================================================================
# PENTING: Override /bin/dpkg busybox dengan dpkg asli SEKARANG
# ================================================================
echo "==> Overriding busybox dpkg dengan ELF binary asli..."
for candidate in /usr/bin/dpkg /bin/dpkg; do
    if [ -f "$candidate" ] && file "$candidate" 2>/dev/null | grep -q ELF; then
        sudo mkdir -p "$BUILD_DIR/usr/bin"
        sudo cp "$candidate" "$BUILD_DIR/usr/bin/dpkg"
        sudo chmod 755 "$BUILD_DIR/usr/bin/dpkg"
        sudo rm -f "$BUILD_DIR/bin/dpkg"
        sudo ln -sf /usr/bin/dpkg "$BUILD_DIR/bin/dpkg"
        echo "   OK: /bin/dpkg -> /usr/bin/dpkg (ELF dari $candidate)"
        ldd "$candidate" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
            [ -f "$lib" ] || continue
            sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
            sudo cp -n "$lib" "$BUILD_DIR$(dirname "$lib")/" 2>/dev/null || true
        done
        break
    fi
done

for candidate in /usr/bin/dpkg-deb /bin/dpkg-deb; do
    if [ -f "$candidate" ] && file "$candidate" 2>/dev/null | grep -q ELF; then
        sudo cp "$candidate" "$BUILD_DIR/usr/bin/dpkg-deb"
        sudo chmod 755 "$BUILD_DIR/usr/bin/dpkg-deb"
        sudo rm -f "$BUILD_DIR/bin/dpkg-deb"
        sudo ln -sf /usr/bin/dpkg-deb "$BUILD_DIR/bin/dpkg-deb"
        ldd "$candidate" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
            [ -f "$lib" ] || continue
            sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
            sudo cp -n "$lib" "$BUILD_DIR$(dirname "$lib")/" 2>/dev/null || true
        done
        break
    fi
done

for candidate in /usr/bin/dpkg-query /bin/dpkg-query; do
    if [ -f "$candidate" ] && file "$candidate" 2>/dev/null | grep -q ELF; then
        sudo cp "$candidate" "$BUILD_DIR/usr/bin/dpkg-query"
        sudo chmod 755 "$BUILD_DIR/usr/bin/dpkg-query"
        sudo rm -f "$BUILD_DIR/bin/dpkg-query"
        sudo ln -sf /usr/bin/dpkg-query "$BUILD_DIR/bin/dpkg-query"
        ldd "$candidate" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
            [ -f "$lib" ] || continue
            sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
            sudo cp -n "$lib" "$BUILD_DIR$(dirname "$lib")/" 2>/dev/null || true
        done
        break
    fi
done

echo "==> [5/10] Menyalin library dan binaries..."

copy_binary_with_libs() {
    local SRC="$1"
    local DEST_DIR="$2"

    if [ ! -f "$SRC" ]; then
        echo "      WARNING: $SRC not found, skipping"
        return 0
    fi

    if [ -z "$DEST_DIR" ]; then
        local REL_PATH="${SRC#/}"
        local DEST_PATH="$BUILD_DIR/$REL_PATH"
        sudo mkdir -p "$(dirname "$DEST_PATH")"
        sudo cp "$SRC" "$DEST_PATH"
        sudo chmod 755 "$DEST_PATH"
    else
        sudo mkdir -p "$DEST_DIR"
        sudo cp "$SRC" "$DEST_DIR/$(basename $SRC)"
        sudo chmod 755 "$DEST_DIR/$(basename $SRC)"
    fi

    ldd "$SRC" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
        if [ -f "$lib" ]; then
            local LIBDEST="$BUILD_DIR$(dirname "$lib")"
            sudo mkdir -p "$LIBDEST"
            sudo cp -n "$lib" "$LIBDEST/" 2>/dev/null || true
        fi
    done
}

copy_full_with_deps() {
    local SRC="$1"
    local DEST_DIR="$2"
    [ -f "$SRC" ] || return 0

    sudo mkdir -p "$DEST_DIR"
    sudo cp "$SRC" "$DEST_DIR/"
    sudo chmod 755 "$DEST_DIR/$(basename $SRC)"

    ldd "$SRC" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
        if [ -f "$lib" ]; then
            local LIB_DEST_DIR="$BUILD_DIR$(dirname "$lib")"
            sudo mkdir -p "$LIB_DEST_DIR"
            sudo cp -n "$lib" "$LIB_DEST_DIR/" 2>/dev/null || true
        fi
    done

    for ld in /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /lib64/ld-linux-x86-64.so.2; do
        if [ -f "$ld" ]; then
            local LD_DEST="$BUILD_DIR$(dirname "$ld")"
            sudo mkdir -p "$LD_DEST"
            sudo cp -n "$ld" "$LD_DEST/" 2>/dev/null || true
        fi
    done
}

echo "==> [5a/10] Menyalin apt, apt-get, dpkg binaries..."

if command -v apt >/dev/null 2>&1; then
    for bin in apt apt-get apt-cache dpkg dpkg-deb; do
        BIN_PATH=$(command -v $bin 2>/dev/null || true)
        if [ -n "$BIN_PATH" ] && [ -f "$BIN_PATH" ]; then
            copy_binary_with_libs "$BIN_PATH" "$BUILD_DIR/usr/bin"
            echo "   Copied: $bin"
        fi
    done

    echo "   Copying dpkg dependencies (ldconfig, update-alternatives, start-stop-daemon)..."
    
    if [ -f /usr/sbin/ldconfig ]; then
        copy_binary_with_libs "/usr/sbin/ldconfig" "$BUILD_DIR/usr/sbin"
        sudo ln -sf /usr/sbin/ldconfig "$BUILD_DIR/sbin/ldconfig" 2>/dev/null || true
        echo "      Copied: ldconfig"
    elif [ -f /sbin/ldconfig ]; then
        copy_binary_with_libs "/sbin/ldconfig" "$BUILD_DIR/sbin"
        sudo ln -sf /sbin/ldconfig "$BUILD_DIR/usr/sbin/ldconfig" 2>/dev/null || true
        echo "      Copied: ldconfig from /sbin"
    else
        echo "      WARNING: ldconfig not found!"
    fi

    if [ -f /usr/bin/update-alternatives ]; then
        copy_binary_with_libs "/usr/bin/update-alternatives" "$BUILD_DIR/usr/bin"
        echo "      Copied: update-alternatives"
    fi

    if [ -f /usr/sbin/start-stop-daemon ]; then
        copy_binary_with_libs "/usr/sbin/start-stop-daemon" "$BUILD_DIR/usr/sbin"
        sudo ln -sf /usr/sbin/start-stop-daemon "$BUILD_DIR/sbin/start-stop-daemon" 2>/dev/null || true
        echo "      Copied: start-stop-daemon"
    elif [ -f /sbin/start-stop-daemon ]; then
        copy_binary_with_libs "/sbin/start-stop-daemon" "$BUILD_DIR/sbin"
        echo "      Copied: start-stop-daemon from /sbin"
    fi

    if [ -f /usr/bin/deb-systemd-helper ]; then
        copy_binary_with_libs "/usr/bin/deb-systemd-helper" "$BUILD_DIR/usr/bin"
        echo "      Copied: deb-systemd-helper (optional)"
    fi

    if [ -f /usr/bin/deb-systemd-invoke ]; then
        copy_binary_with_libs "/usr/bin/deb-systemd-invoke" "$BUILD_DIR/usr/bin"
        echo "      Copied: deb-systemd-invoke (optional)"
    fi

    echo "   Copying all dpkg-* binaries..."
    for dpkg_bin in /usr/bin/dpkg-*; do
        [ -f "$dpkg_bin" ] || continue
        BNAME=$(basename "$dpkg_bin")
        sudo cp "$dpkg_bin" "$BUILD_DIR/usr/bin/$BNAME"
        sudo chmod 755 "$BUILD_DIR/usr/bin/$BNAME"
        sudo rm -f "$BUILD_DIR/bin/$BNAME"
        sudo ln -sf "/usr/bin/$BNAME" "$BUILD_DIR/bin/$BNAME"
        if file "$dpkg_bin" 2>/dev/null | grep -q ELF; then
            ldd "$dpkg_bin" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
                [ -f "$lib" ] || continue
                sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
                sudo cp -n "$lib" "$BUILD_DIR$(dirname "$lib")/" 2>/dev/null || true
            done
            echo "      ELF: $BNAME"
        else
            echo "      script: $BNAME"
        fi
    done

    if [ -f /usr/bin/apt-key ]; then
        copy_binary_with_libs "/usr/bin/apt-key" "$BUILD_DIR/usr/bin"
        echo "   Copied: apt-key"
    fi

    for gpgbin in gpg gpgv; do
        GPGPATH="$(command -v $gpgbin 2>/dev/null)" || continue
        if [ -f "$GPGPATH" ]; then
            copy_binary_with_libs "$GPGPATH" "$BUILD_DIR/usr/bin"
            echo "   Copied: $gpgbin"
        fi
    done

    echo "   Copying GPG trusted keys..."
    [ -f /etc/apt/trusted.gpg ] && sudo cp /etc/apt/trusted.gpg "$BUILD_DIR/etc/apt/" 2>/dev/null || true
    [ -d /etc/apt/trusted.gpg.d ] && sudo cp -r /etc/apt/trusted.gpg.d "$BUILD_DIR/etc/apt/" 2>/dev/null || true
    [ -d /usr/share/keyrings ] && sudo cp -r /usr/share/keyrings "$BUILD_DIR/usr/share/" 2>/dev/null || true
    [ -d /usr/share/gnupg ] && sudo cp -r /usr/share/gnupg "$BUILD_DIR/usr/share/" 2>/dev/null || true
    [ -d /etc/gnupg ] && { sudo mkdir -p "$BUILD_DIR/etc/gnupg"; sudo cp -r /etc/gnupg/* "$BUILD_DIR/etc/gnupg/" 2>/dev/null || true; }

    echo "   Copying APT methods..."
    if [ -d /usr/lib/apt/methods ]; then
        for method in /usr/lib/apt/methods/*; do
            [ -f "$method" ] || continue
            copy_binary_with_libs "$method"
        done
        sudo mkdir -p "$BUILD_DIR/usr/lib/apt"
        sudo cp -a /usr/lib/apt/methods "$BUILD_DIR/usr/lib/apt/"
    fi

    echo "   Copying extra APT/dpkg libraries..."
    for lib in \
        /lib/x86_64-linux-gnu/libseccomp.so.2 \
        /lib/x86_64-linux-gnu/libgnutls.so.30 \
        /lib/x86_64-linux-gnu/libsystemd.so.0 \
        /lib/x86_64-linux-gnu/libapt-pkg.so.6.0 \
        /lib/x86_64-linux-gnu/libtasn1.so.6 \
        /lib/x86_64-linux-gnu/libp11-kit.so.0 \
        /lib/x86_64-linux-gnu/libidn2.so.0 \
        /lib/x86_64-linux-gnu/libunistring.so.2 \
        /lib/x86_64-linux-gnu/libnettle.so.8 \
        /lib/x86_64-linux-gnu/libhogweed.so.6 \
        /lib/x86_64-linux-gnu/libgmp.so.10 \
        /lib/x86_64-linux-gnu/libffi.so.8 \
        /lib/x86_64-linux-gnu/libdpkg.so.0 \
        /usr/lib/x86_64-linux-gnu/libdpkg.so.0 \
        /lib/x86_64-linux-gnu/libselinux.so.1 \
        /lib/x86_64-linux-gnu/libpcre2-8.so.0 \
        /lib/x86_64-linux-gnu/libacl.so.1 \
        /lib/x86_64-linux-gnu/libbz2.so.1.0 \
        /lib/x86_64-linux-gnu/liblzma.so.5 \
        /lib/x86_64-linux-gnu/libmd.so.0 \
        /usr/lib/x86_64-linux-gnu/libstdc++.so.6 \
        /lib/x86_64-linux-gnu/libgcc_s.so.1
    do
        if [ -f "$lib" ]; then
            sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
            sudo cp -L "$lib" "$BUILD_DIR$(dirname "$lib")/" 2>/dev/null || true
        fi
    done

    for lib in /lib/x86_64-linux-gnu/libapt-*.so* /usr/lib/x86_64-linux-gnu/libapt-*.so*; do
        [ -f "$lib" ] || continue
        sudo mkdir -p "$BUILD_DIR$(dirname "$lib")"
        sudo cp -L "$lib" "$BUILD_DIR$(dirname "$lib")/" 2>/dev/null || true
    done

    if [ -d /usr/share/dpkg ]; then
        sudo cp -a /usr/share/dpkg/* "$BUILD_DIR/usr/share/dpkg/" 2>/dev/null || true
    fi

    sudo tee "$BUILD_DIR/usr/share/dpkg/cputable" > /dev/null << 'CPUTABLE'
# <cpu>                <alias>
amd64           x86-64
x86_64          x86-64
i386            i686
i686            i386
arm64           aarch64
aarch64         arm64
CPUTABLE

    sudo tee "$BUILD_DIR/usr/share/dpkg/tupletable" > /dev/null << 'TUPLEEOF'
# <builtin>      <tuple>
linux-gnu       x86_64-linux-gnu
linux-gnu       i686-linux-gnu
linux-gnu       aarch64-linux-gnu
TUPLEEOF

    sudo tee "$BUILD_DIR/usr/share/dpkg/abitable" > /dev/null << 'ABITABLE'
# <abi>  <builtin>
base    base
gnu     gnu
gnueabi gnueabi
gnueabihf gnueabihf
ABITABLE

    if [ -d /etc/ssl/certs ]; then
        sudo mkdir -p "$BUILD_DIR/etc/ssl"
        sudo cp -a /etc/ssl/certs "$BUILD_DIR/etc/ssl/"
    fi

    UBUNTU_CODENAME=$(grep -oP '(?<=UBUNTU_CODENAME=)\S+' /etc/os-release 2>/dev/null || true)
    if [ -n "$UBUNTU_CODENAME" ]; then
        HOST_DISTRO="$UBUNTU_CODENAME"
        echo "   Detected Ubuntu base codename: $HOST_DISTRO"
    else
        LSB_DISTRO=$(lsb_release -cs 2>/dev/null || true)
        case "$LSB_DISTRO" in
            focal|jammy|noble|kinetic|lunar|mantic|bionic|xenial)
                HOST_DISTRO="$LSB_DISTRO"
                echo "   Detected Ubuntu codename: $HOST_DISTRO"
                ;;
            *)
                UPSTREAM=$(grep -oP '(?<=DISTRIB_CODENAME=)\S+' /etc/upstream-release 2>/dev/null || true)
                if [ -n "$UPSTREAM" ]; then
                    HOST_DISTRO="$UPSTREAM"
                    echo "   Detected upstream Ubuntu codename: $HOST_DISTRO"
                else
                    HOST_DISTRO="jammy"
                    echo "   WARNING: Cannot detect Ubuntu codename, fallback to jammy"
                fi
                ;;
        esac
    fi

    sudo tee "$BUILD_DIR/etc/apt/sources.list" > /dev/null << SOURCESEOF
deb http://archive.ubuntu.com/ubuntu ${HOST_DISTRO} main universe
deb http://archive.ubuntu.com/ubuntu ${HOST_DISTRO}-updates main universe
deb http://security.ubuntu.com/ubuntu ${HOST_DISTRO}-security main universe
SOURCESEOF
    echo "   Created sources.list for: $HOST_DISTRO"

    sudo tee "$BUILD_DIR/etc/apt/apt.conf.d/00farewell" > /dev/null << 'APTCONF'
APT::Architecture "amd64";
APT::NeverAutoRemove { ".*" };
Acquire::AllowInsecureRepositories "true";
Acquire::Check-Valid-Until "false";
APT::Sandbox::User "root";
APT::Get::AllowUnauthenticated "true";
APT::Get::Assume-Yes "false";
APT::Get::HideAutoRemove "true";
APT::Update::Post-Invoke-Success { "" };
Debug::NoLocking "true";
DPKG::Options {
    "--force-overwrite";
    "--force-confdef";
    "--force-confold";
    "--force-unsafe-io";
    "--no-triggers";
};
APTCONF

    sudo tee "$BUILD_DIR/etc/dpkg/dpkg.cfg.d/farewell" > /dev/null << 'DPKGCFG'
force-unsafe-io
no-triggers
DPKGCFG

    echo "   apt binary dan library berhasil disalin."
else
    echo "   WARNING: apt tidak ditemukan di host"
fi

sudo tee "$BUILD_DIR/var/lib/dpkg/status" > /dev/null << 'DPKGSTATUS'
Package: dpkg
Status: install ok installed
Priority: required
Section: admin
Installed-Size: 1
Maintainer: Farewell Party OS <root@farewell.local>
Architecture: amd64
Version: 1.0.0
Description: dpkg package manager

Package: apt
Status: install ok installed
Priority: required
Section: admin
Installed-Size: 1
Maintainer: Farewell Party OS <root@farewell.local>
Architecture: amd64
Version: 1.0.0
Description: APT package manager

DPKGSTATUS

sudo touch "$BUILD_DIR/var/lib/dpkg/available"

echo "==> [5b/10] Menyalin NSS resolver libraries..."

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

echo "==> [5d/10] Menyalin tar dari host (bukan busybox)..."

TAR_PATH=""
for candidate in /usr/bin/tar /bin/tar; do
    if [ -f "$candidate" ] && file "$candidate" 2>/dev/null | grep -q ELF; then
        TAR_PATH="$candidate"
        break
    fi
done

if [ -n "$TAR_PATH" ]; then
    sudo cp "$TAR_PATH" "$BUILD_DIR/usr/bin/tar"
    sudo chmod 755 "$BUILD_DIR/usr/bin/tar"
    sudo rm -f "$BUILD_DIR/bin/tar"
    sudo ln -sf /usr/bin/tar "$BUILD_DIR/bin/tar"
    echo "   Copied: tar dari $TAR_PATH"
    ldd "$TAR_PATH" 2>/dev/null | grep -oP '/[^ ]+\.so[^ ]*' | while read -r lib; do
        if [ -f "$lib" ]; then
            LIBDEST="$BUILD_DIR$(dirname "$lib")"
            sudo mkdir -p "$LIBDEST"
            sudo cp -n "$lib" "$LIBDEST/" 2>/dev/null || true
        fi
    done
    echo "   Verifikasi tar:"
    sudo chroot "$BUILD_DIR" /usr/bin/tar --version 2>/dev/null | head -1 || echo "   WARNING: tar tidak berfungsi"
else
    echo "   WARNING: tar ELF binary tidak ditemukan, menggunakan busybox tar"
    sudo ln -sf /bin/busybox "$BUILD_DIR/bin/tar" 2>/dev/null || true
fi

echo "==> [6/10] Membuat file konfigurasi..."

sudo bash -c "printf 'nameserver 10.0.2.3\n' > '$BUILD_DIR/etc/resolv.conf'"
sudo chmod 644 "$BUILD_DIR/etc/resolv.conf"

sudo tee "$BUILD_DIR/etc/nsswitch.conf" > /dev/null << 'EOF'
passwd:         files
group:          files
shadow:         files
hosts:          files dns
networks:       files
protocols:      files
services:       files
ethers:         files
rpc:            files
EOF

sudo tee "$BUILD_DIR/etc/hosts" > /dev/null << 'EOF'
127.0.0.1   localhost localhost.localdomain
127.0.1.1   farewell farewell.localdomain
::1         localhost ip6-localhost ip6-loopback
EOF

sudo tee "$BUILD_DIR/etc/host.conf" > /dev/null << 'HOSTCONF'
order hosts,bind
multi on
HOSTCONF

sudo tee "$BUILD_DIR/etc/issue" > /dev/null << 'ISSUEEOF'

============================================
      Welcome to Farewell Party OS
      Please login to continue
============================================

ISSUEEOF

sudo tee "$BUILD_DIR/etc/profile" > /dev/null << 'PROFILEEOF'
clear
if [ -f /etc/motd ]; then
    cat /etc/motd
fi
echo "==> Welcome to Farewell Party OS <=="
echo "==> Multi-user Mode <=="
echo "==> Hello, $(whoami)! <=="
echo " "
echo "Network is available for ALL users:"
echo "  ping google.com  - Test connectivity"
echo "  wget <url>       - Download files"
echo "  curl <url>       - Transfer data"
echo " "
if [ "$(whoami)" = "root" ]; then
    echo "Package Manager (party) - ROOT only:"
    echo "  party update           # Update package lists"
    echo "  party install tree     # Install tree package"
    echo "  party install figlet   # Install figlet package"
    echo "  party search <name>    # Search for packages"
    echo "  party help             # Show all commands"
    echo " "
fi
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin
export PS1='\u@farewell:\w\$ '
export LD_LIBRARY_PATH=/lib:/lib/x86_64-linux-gnu:/usr/lib:/usr/lib/x86_64-linux-gnu
alias ll='ls -la'
alias ping='ping -c 4'
alias wget='wget --no-check-certificate'
alias curl='curl -k'
PROFILEEOF

sudo tee "$BUILD_DIR/root/.profile" > /dev/null << 'ROOTPROFILE'
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin
export PS1='\u@farewell:\w\$ '
export LD_LIBRARY_PATH=/lib:/lib/x86_64-linux-gnu:/usr/lib:/usr/lib/x86_64-linux-gnu
alias ll='ls -la'
alias ping='ping -c 4'
alias wget='wget --no-check-certificate'
alias curl='curl -k'
alias party='/bin/party'
ROOTPROFILE

for user in henn hann viii kids; do
    sudo tee "$BUILD_DIR/home/$user/.profile" > /dev/null << USERPROFILE
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin
export PS1='\u@farewell:\w\$ '
export LD_LIBRARY_PATH=/lib:/lib/x86_64-linux-gnu:/usr/lib:/usr/lib/x86_64-linux-gnu
alias ll='ls -la'
alias ping='ping -c 4'
alias wget='wget --no-check-certificate'
alias curl='curl -k'
USERPROFILE
done

sudo chmod 750 "$BUILD_DIR/root"

echo "==> [7/10] Membuat wrapper script 'party' (ROOT only)..."

sudo tee "$BUILD_DIR/bin/party" > /dev/null << 'PARTYEOF'
#!/bin/sh
# party — Farewell Party OS Package Manager (ROOT ONLY)

if [ "$(id -u)" != "0" ]; then
    echo "=================================================="
    echo "  ERROR: party package manager dapat dijalankan"
    echo "         hanya oleh root! (root only)"
    echo "=================================================="
    echo ""
    echo "Silakan login sebagai root untuk menggunakan party:"
    echo "  su -"
    echo "  atau login langsung sebagai root"
    exit 1
fi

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

echo "==> [8/10] Membuat init script..."

sudo bash -c "cat > '$BUILD_DIR/init' << 'INITEOF'
#!/bin/sh

/bin/mount -t proc proc /proc
/bin/mount -t sysfs sysfs /sys
/bin/mount -t devtmpfs devtmpfs /dev

mkdir -p /dev/pts
/bin/mount -t devpts devpts /dev/pts
/bin/mount -t tmpfs tmpfs /tmp

echo 'farewell' > /proc/sys/kernel/hostname

rm -f /var/lib/dpkg/lock           2>/dev/null
rm -f /var/lib/dpkg/lock-frontend  2>/dev/null
rm -f /var/lib/apt/lists/lock      2>/dev/null
rm -f /var/cache/apt/archives/lock 2>/dev/null

mkdir -p /var/lib/dpkg/info /var/lib/dpkg/updates /var/lib/dpkg/triggers
mkdir -p /var/lib/dpkg/alternatives
mkdir -p /etc/alternatives
mkdir -p /var/lib/apt/lists/partial
mkdir -p /var/cache/apt/archives/partial
touch /var/lib/dpkg/status
touch /var/lib/dpkg/available

exec < /dev/console > /dev/console 2> /dev/console

clear

if [ -f /etc/issue ]; then
    cat /etc/issue
fi

echo ''
echo 'Setting up network (for ALL users)...'

CONFIGURED=0
for IFACE in eth0 ens3 enp0s3 enp0s8; do
    if /bin/ip link show \"\$IFACE\" >/dev/null 2>&1; then
        /bin/ip link set \"\$IFACE\" up
        /bin/ip addr add 10.0.2.15/24 dev \"\$IFACE\"
        /bin/ip route add default via 10.0.2.2 dev \"\$IFACE\" 2>/dev/null || true
        echo \"Network configured on \$IFACE\"
        echo \"IP: 10.0.2.15 | Gateway: 10.0.2.2 | DNS: 10.0.2.3 (QEMU)\"
        CONFIGURED=1
        break
    fi
done

/bin/ip link set lo up 2>/dev/null || true
/bin/ip addr add 127.0.0.1/8 dev lo 2>/dev/null || true

printf 'nameserver 10.0.2.3\\n' > /etc/resolv.conf

if [ \"\$CONFIGURED\" = '0' ]; then
    echo 'WARNING: No network interface found.'
fi

echo ''

while true; do
    /bin/login
    echo 'Login shell exited. Restarting...'
    sleep 1
done
INITEOF"

sudo chmod 755 "$BUILD_DIR/init"
sudo dos2unix "$BUILD_DIR/init" 2>/dev/null || true

echo "==> [9/10] Verifikasi dan final-override dpkg binary..."

if [ -f "$BUILD_DIR/usr/bin/dpkg" ] && file "$BUILD_DIR/usr/bin/dpkg" 2>/dev/null | grep -q ELF; then
    echo "   OK: /usr/bin/dpkg adalah ELF binary"
else
    echo "   WARNING: /usr/bin/dpkg bukan ELF, mencoba copy ulang..."
    for candidate in /usr/bin/dpkg /bin/dpkg; do
        if [ -f "$candidate" ] && file "$candidate" 2>/dev/null | grep -q ELF; then
            sudo cp "$candidate" "$BUILD_DIR/usr/bin/dpkg"
            sudo chmod 755 "$BUILD_DIR/usr/bin/dpkg"
            echo "   Copied dpkg dari $candidate"
            break
        fi
    done
fi

echo "   Final-forcing /bin/dpkg -> /usr/bin/dpkg ..."
sudo rm -f "$BUILD_DIR/bin/dpkg"
sudo ln -sf /usr/bin/dpkg "$BUILD_DIR/bin/dpkg"

for tool in dpkg dpkg-deb dpkg-query; do
    BIN="$BUILD_DIR/bin/$tool"
    if [ -L "$BIN" ]; then
        T=$(readlink "$BIN")
        if echo "$T" | grep -q busybox; then
            echo "   FIXING $tool: symlink ke busybox, paksa ke /usr/bin/$tool"
            sudo rm -f "$BIN"
            sudo ln -sf /usr/bin/$tool "$BIN"
        fi
    fi
done

if [ -f "$BUILD_DIR/usr/sbin/ldconfig" ] || [ -f "$BUILD_DIR/sbin/ldconfig" ]; then
    echo "   OK: ldconfig tersedia"
else
    echo "   WARNING: ldconfig tidak ditemukan, dpkg mungkin akan warning"
fi

echo "==> Setting ownership home directories (menggunakan UID numeric, BUKAN username)..."
sudo chown -R 0:0 "$BUILD_DIR/root"
sudo chown -R 1001:1001 "$BUILD_DIR/home/henn" 2>/dev/null
sudo chown -R 1002:1002 "$BUILD_DIR/home/hann" 2>/dev/null
sudo chown -R 1003:1003 "$BUILD_DIR/home/viii" 2>/dev/null
sudo chown -R 1004:1004 "$BUILD_DIR/home/kids" 2>/dev/null

sudo chmod 750 "$BUILD_DIR/home/henn" 2>/dev/null
sudo chmod 750 "$BUILD_DIR/home/hann" 2>/dev/null
sudo chmod 750 "$BUILD_DIR/home/viii" 2>/dev/null
sudo chmod 750 "$BUILD_DIR/home/kids" 2>/dev/null
sudo chmod 1777 "$BUILD_DIR/tmp"

echo "==> [10/10] Mengemas filesystem ke multi.gz..."

cd "$BUILD_DIR"
sudo find . -print | sudo cpio -o -H newc 2>/dev/null | gzip > "$OSBOOT_DIR/multi.gz"
sudo chmod 644 "$OSBOOT_DIR/multi.gz"

if [ ! -f "$OSBOOT_DIR/multi.gz" ] || [ ! -s "$OSBOOT_DIR/multi.gz" ]; then
    echo "ERROR: Failed to create multi.gz!"
    exit 1
fi

cd "$BASE_DIR"
sudo rm -rf "$BUILD_DIR"

echo ""
echo "=================================================="
echo " Multi-user filesystem selesai!"
echo " Output: $OSBOOT_DIR/multi.gz"
echo " Ukuran: $(ls -lh "$OSBOOT_DIR/multi.gz" | awk '{print $5}')"
echo "=================================================="
echo ""
echo " Akun yang tersedia:"
echo "   root  / root123"
echo "   henn  / henn123"
echo "   hann  / hann123"
echo "   viii  / viii123"
echo "   kids  / kids123"
echo ""
echo " Fitur:"
echo "   - DNS: QEMU 10.0.2.3 (ping/wget/curl ke DOMAIN untuk SEMUA user)"
echo "   - dpkg: real ELF binary (bukan busybox)"
echo "   - ldconfig, update-alternatives, start-stop-daemon: tersedia"
echo "   - apt lock: dihapus di init + di tiap party call"
echo "   - PARTY Package Manager: ROOT only"
echo "   - party update && party install tree/figlet (hanya root)"
echo "=================================================="
