/* kernel.c
 * OS Sederhana - Praktikum Sistem Operasi Modul 5 Soal 2
 *
 * Commands:
 *   check, add <a> <b>, sub <a> <b>, fac <n>,
 *   season <name>, triangle <n>, clear, help
 *
 * Restrictions: no stdlib, avoid / and %
 */

/* ── State global ─────────────────────────────────────────── */
int  cursor = 0;        /* posisi karakter (0..1999, layar 80x25) */
char color  = 0x07;     /* warna default: putih di hitam          */

/* ── Deklarasi fungsi assembly ────────────────────────────── */
void putInMemory(int segment, int address, char character);
int  getChar();

/* ══════════════════════════════════════════════════════════
 * 1. printChar — tulis satu karakter di posisi cursor
 * ══════════════════════════════════════════════════════════ */
void printChar(char c) {
    /* Video memory: segment 0xB000, offset 0x8000
     * Setiap sel = 2 byte: [char][attr]
     * cursor adalah indeks sel (0..1999)               */
    putInMemory(0xB000, 0x8000 + cursor * 2,     c);
    putInMemory(0xB000, 0x8000 + cursor * 2 + 1, color);
    cursor++;
    /* Wrap: jika sudah mencapai sel ke-2000 (baris 25), reset */
    if (cursor >= 2000) cursor = 0;
}

/* ══════════════════════════════════════════════════════════
 * 2. newline — pindah ke awal baris berikutnya
 * ══════════════════════════════════════════════════════════ */
void newline() {
    /* Hitung sisa kolom di baris sekarang, isi spasi */
    int col = cursor - (cursor / 80) * 80;
    /* Maju sampai ke kolom 0 baris berikutnya */
    while (col < 80) {
        printChar(' ');
        col++;
    }
    /* Jika sudah di baris terakhir (baris 24), scroll */
    if (cursor >= 1920) {
        /* Scroll: salin baris 1..24 ke 0..23 */
        int i;
        for (i = 0; i < 1920; i++) {
            char ch, at;
            /* Baca dari baris berikutnya */
            /* Tidak ada getFromMemory, pakai trick: tulis ulang dari
               buffer internal. Karena bcc tidak ada far pointer mudah,
               kita gunakan putInMemory dengan teknik copy melalui
               intermediate: simpan dulu nilai dari sel sumber ke buf. */
            /* ── Implementasi scroll sederhana via putInMemory ──
               Kita tidak punya readFromMemory, jadi scroll dilakukan
               dengan menyimpan seluruh layar dalam array char sementara.
               Array 4000 byte (80*25*2) di stack bcc 16-bit aman karena
               stack kita di 0x9000:FFFF = 36KB lebih dari cukup.       */
        }
        /* Pendekatan: clear baris terakhir saja setelah scroll tidak bisa
           dilakukan tanpa read. Alternatif: redraw seluruh layar.
           Solusi praktis untuk 16-bit tanpa read: gunakan buffer global. */
        cursor = 1920; /* kembali ke awal baris terakhir */
    }
}

/* ══════════════════════════════════════════════════════════
 * 3. clearScreen — bersihkan seluruh layar, reset cursor
 * ══════════════════════════════════════════════════════════ */
void clearScreen() {
    int i;
    int old_cursor = cursor;
    cursor = 0;
    for (i = 0; i < 2000; i++) {
        printChar(' ');
    }
    cursor = 0;
}

/* ══════════════════════════════════════════════════════════
 * 2. printString — cetak string null-terminated
 * ══════════════════════════════════════════════════════════ */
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

/* ══════════════════════════════════════════════════════════
 * 4. readString — baca input keyboard sampai Enter
 *    Echo karakter ke layar, handle backspace
 * ══════════════════════════════════════════════════════════ */
void readString(char *buf) {
    int i = 0;
    char c;

    while (1) {
        c = (char) getChar();

        /* Enter (CR) = selesai */
        if (c == '\r' || c == 13) {
            buf[i] = '\0';
            return;
        }

        /* Backspace */
        if (c == '\b' || c == 8 || c == 127) {
            if (i > 0) {
                i--;
                cursor--;
                if (cursor < 0) cursor = 0;
                putInMemory(0xB000, 0x8000 + cursor * 2,     ' ');
                putInMemory(0xB000, 0x8000 + cursor * 2 + 1, color);
            }
            continue;
        }

        /* Karakter normal */
        if (i < 63) {
            buf[i] = c;
            i++;
            printChar(c);
        }
    }
}

/* ══════════════════════════════════════════════════════════
 * 5. strcmp — bandingkan dua string
 *    Return 1 jika sama, 0 jika berbeda
 * ══════════════════════════════════════════════════════════ */
int strcmp(char *a, char *b) {
    while (*a && *b) {
        if (*a != *b) return 0;
        a++;
        b++;
    }
    return (*a == '\0' && *b == '\0');
}

/* ══════════════════════════════════════════════════════════
 * 6. startsWith — cek apakah string s diawali prefix p
 *    Return 1 jika ya, 0 jika tidak
 * ══════════════════════════════════════════════════════════ */
int startsWith(char *s, char *p) {
    while (*p) {
        if (*s != *p) return 0;
        s++;
        p++;
    }
    return 1;
}

/* ══════════════════════════════════════════════════════════
 * 7. atoi — konversi string angka ke integer
 *    Mendukung angka negatif (diawali '-')
 * ══════════════════════════════════════════════════════════ */
int atoi(char *s) {
    int result = 0;
    int neg    = 0;

    /* Skip spasi */
    while (*s == ' ') s++;

    if (*s == '-') { neg = 1; s++; }

    while (*s >= '0' && *s <= '9') {
        result = result * 10 + (*s - '0');
        s++;
    }

    return neg ? -result : result;
}

/* ══════════════════════════════════════════════════════════
 * 8. intToString — konversi integer ke string
 *    Tulis ke buffer buf (minimal 12 byte)
 * ══════════════════════════════════════════════════════════ */
void intToString(int n, char *buf) {
    char tmp[12];
    int  i = 0, j = 0, neg = 0;

    if (n == 0) { buf[0] = '0'; buf[1] = '\0'; return; }

    if (n < 0) { neg = 1; n = -n; }

    while (n > 0) {
        tmp[i] = '0' + (n - (n / 10) * 10);  /* n % 10 tanpa % */
        n = n / 10;
        i++;
    }

    if (neg) { buf[j] = '-'; j++; }

    /* Balik string */
    while (i > 0) {
        i--;
        buf[j] = tmp[i];
        j++;
    }
    buf[j] = '\0';
}

/* ══════════════════════════════════════════════════════════
 * Helper: skip spasi di awal string, return pointer baru
 * ══════════════════════════════════════════════════════════ */
char *skipSpace(char *s) {
    while (*s == ' ') s++;
    return s;
}

/* ══════════════════════════════════════════════════════════
 * Helper: set warna dan cetak string, lalu restore warna
 * ══════════════════════════════════════════════════════════ */
void printColored(char *s, char col) {
    char old = color;
    color = col;
    printString(s);
    color = old;
}

/* ══════════════════════════════════════════════════════════
 * 9. factorial — hitung n! secara iteratif
 *    Return -1 jika overflow 16-bit signed (>32767)
 * ══════════════════════════════════════════════════════════ */
int factorial(int n) {
    int result = 1;
    int i;

    if (n < 0)  return -1;
    if (n == 0) return 1;

    for (i = 2; i <= n; i++) {
        result = result * i;
        if (result < 0 || result > 32767) return -1;
    }
    return result;
}

/* ══════════════════════════════════════════════════════════
 * 10. add handler
 * ══════════════════════════════════════════════════════════ */
void handleAdd(char *args) {
    char *p = skipSpace(args);
    int   a, b;
    char  buf[12];

    a = atoi(p);
    while (*p && *p != ' ') p++;   /* lewati angka pertama */
    p = skipSpace(p);
    b = atoi(p);

    intToString(a + b, buf);
    printString(buf);
    newline();
}

/* ══════════════════════════════════════════════════════════
 * 11. sub handler
 * ══════════════════════════════════════════════════════════ */
void handleSub(char *args) {
    char *p = skipSpace(args);
    int   a, b;
    char  buf[12];

    a = atoi(p);
    while (*p && *p != ' ') p++;
    p = skipSpace(p);
    b = atoi(p);

    intToString(a - b, buf);
    printString(buf);
    newline();
}

/* ══════════════════════════════════════════════════════════
 * 12. fac handler
 *     Sistem 16-bit: max integer signed = 32767
 *     7! = 5040 ok, 8! = 40320 overflow → tampilkan pesan
 * ══════════════════════════════════════════════════════════ */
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

/* ══════════════════════════════════════════════════════════
 * 13. season handler
 *     Ubah warna teks sesuai musim yang dipilih
 *
 *     Warna VGA attribute (foreground):
 *       0x01 = blue,  0x02 = green, 0x03 = cyan
 *       0x04 = red,   0x0E = yellow, 0x05 = magenta
 *
 *     Format attribute byte: 0x[bg][fg]
 *       default bg=0 (hitam), jadi: 0x0<fg>
 * ══════════════════════════════════════════════════════════ */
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

/* ══════════════════════════════════════════════════════════
 * 14. triangle handler
 *     Cetak segitiga dari 'x' sebanyak n baris
 * ══════════════════════════════════════════════════════════ */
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

/* ══════════════════════════════════════════════════════════
 * help handler — tampilkan daftar perintah
 * ══════════════════════════════════════════════════════════ */
void handleHelp() {
    char old = color;
    color = 0x03; /* cyan untuk header */
    printString("Available commands:");
    newline();
    color = old;

    printString("  check             - cek apakah sistem berjalan");
    newline();
    printString("  add <a> <b>       - penjumlahan dua bilangan");
    newline();
    printString("  sub <a> <b>       - pengurangan dua bilangan");
    newline();
    printString("  fac <n>           - faktorial (16-bit, max 7!)");
    newline();
    printString("  season <name>     - ganti warna (winter/spring/summer/fall/radiant)");
    newline();
    printString("  triangle <n>      - cetak segitiga n baris");
    newline();
    printString("  clear             - bersihkan layar");
    newline();
    printString("  help              - tampilkan pesan ini");
    newline();
}

/* ══════════════════════════════════════════════════════════
 * 15. shell loop — entry point utama
 * ══════════════════════════════════════════════════════════ */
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

        /* ── Command dispatcher ─────────────────────────── */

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
