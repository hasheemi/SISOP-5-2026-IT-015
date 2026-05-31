# Final Challenge — OS Sederhana Modul 5 Soal 2

OS 16-bit minimal berbasis Bochs dengan shell interaktif.

## File yang Diedit

| File | Status | Keterangan |
|------|--------|-----------|
| `kernel.asm` | ✅ Lengkap | Implementasi `_getChar` via BIOS int 0x16 |
| `kernel.c` | ✅ Lengkap | Semua fungsi dan command handler |
| `bootloader.asm` | Tidak diubah | Sudah lengkap dari template |
| `bochsrc.txt` | Sesuaikan path | Lihat bagian Konfigurasi |
| `Makefile` | Tidak diubah | Sudah sesuai |

## Konfigurasi `bochsrc.txt`

Template menggunakan `display_library: sdl2`. Pastikan SDL2 sudah terinstall:

```bash
# Linux (Debian/Ubuntu)
sudo apt install bochs bochs-sdl libsdl2-dev

# Sesuaikan path ROM di bochsrc.txt:
# romimage: file=/usr/share/bochs/BIOS-bochs-latest
# vgaromimage: file=/usr/share/vgabios/vgabios.bin

# Cek path yang tersedia:
ls /usr/share/bochs/
ls /usr/share/vgabios/
```

Contoh `bochsrc.txt` yang sudah dikonfigurasi:

```
megs: 32
romimage: file=/usr/share/bochs/BIOS-bochs-latest
vgaromimage: file=/usr/share/vgabios/vgabios.bin
boot: floppy
floppya: 1_44=floppy.img, status=inserted
log: bochslog.txt
mouse: enabled=0
display_library: sdl2
```

> **Catatan:** Jika `sdl2` tidak tersedia, ganti dengan `display_library: x`
> dan install: `sudo apt install bochs-x`

## Build & Run

```bash
# Masuk ke direktori soal
cd /mnt/data3/code/sisop/praktikum/modul5/soal_2/

# Build semua (floppy image + bootloader + kernel)
make build

# Jalankan di Bochs
make run
```

**MacOS:** Gunakan script Docker yang sudah tersedia:

```bash
chmod +x build.sh
./build.sh
bochs -f bochsrc.txt
```

## Fitur & Contoh Output

```
Welcome to Assistant's Last Gift
type 'help'

> check
ok

> add 5 3
8

> sub 10 2
8

> fac 6
720

> fac 120
know your limit little bro.

> season winter      ← teks berubah jadi cyan
winter mode

> season spring      ← teks berubah jadi hijau
spring mode

> season summer      ← teks berubah jadi kuning
summer mode

> season fall        ← teks berubah jadi magenta
fall mode

> season radiant     ← teks berubah jadi merah
radiant mode

> triangle 5
x
xx
xxx
xxxx
xxxxx

> help
Available commands:
  check             - cek apakah sistem berjalan
  add <a> <b>       - penjumlahan dua bilangan
  sub <a> <b>       - pengurangan dua bilangan
  fac <n>           - faktorial (16-bit, max 7!)
  season <name>     - ganti warna (winter/spring/summer/fall/radiant)
  triangle <n>      - cetak segitiga n baris
  clear             - bersihkan layar
  help              - tampilkan pesan ini

> clear
[layar bersih]
```

## Catatan Implementasi

### Batasan Sistem 16-bit
- Integer signed max = **32767**
- Faktorial: 7! = 5040 ✅ | 8! = 40320 ❌ overflow
- Kernel ditulis tanpa stdlib (`-ansi` BCC)
- Operator `/` dan `%` dihindari di beberapa tempat (diganti perkalian balik)

### Warna Season (VGA attribute byte)
| Season  | Warna   | Hex  |
|---------|---------|------|
| winter  | cyan    | 0x03 |
| spring  | green   | 0x02 |
| summer  | yellow  | 0x0E |
| fall    | magenta | 0x05 |
| radiant | red     | 0x04 |

### `_getChar` (kernel.asm)
Menggunakan BIOS interrupt `int 0x16` dengan `AH=0x00`:
- Memblokir hingga ada keypress
- `AL` = ASCII character yang ditekan
- Digunakan untuk `readString()` di kernel.c

### Video Memory Layout
```
Segment : 0xB000
Offset  : 0x8000 + (cursor * 2)     ← character byte
Offset  : 0x8000 + (cursor * 2) + 1 ← attribute/color byte
```
Satu layar = 80 kolom × 25 baris = 2000 karakter = 4000 byte.

## Troubleshooting

| Masalah | Solusi |
|---------|--------|
| `bochs: cannot find SDL2` | `sudo apt install bochs-sdl` atau ganti ke `display_library: x` |
| `bcc: command not found` | `sudo apt install bcc` |
| `ld86: command not found` | `sudo apt install bin86` |
| Layar hitam di Bochs | Cek path `romimage` dan `vgaromimage` di `bochsrc.txt` |
| `DISK ERROR` muncul | Jalankan `make build` ulang, pastikan `floppy.img` ter-generate |
| Keyboard tidak respons | Pastikan Bochs window aktif (klik dulu), lalu ketik |
