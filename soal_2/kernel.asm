; kernel.asm
; Entry point dan fungsi low-level untuk OS sederhana
bits 16

global _start
global _putInMemory
global _getChar
extern _main

; ─────────────────────────────────────────────────────────────
; _start: entry point yang dipanggil oleh bootloader
; Setup segment registers, lalu panggil _main dari kernel.c
; ─────────────────────────────────────────────────────────────
_start:
    cli

    mov ax, cs
    mov ds, ax
    mov es, ax

    mov ax, 0x9000
    mov ss, ax
    mov sp, 0xFFFE

    mov ah, 0x0e
    mov al, 'A'
    int 0x10

    sti

    call _main

    mov ah, 0x0e
    mov al, 'B'
    int 0x10

.hang:
    jmp .hang

; ─────────────────────────────────────────────────────────────
; void putInMemory(int segment, int address, char character)
; Tulis satu karakter ke video memory di segment:address
; ─────────────────────────────────────────────────────────────
_putInMemory:
    push bp
    mov  bp, sp
    push ds

    mov  ax, [bp+4]     ; segment
    mov  si, [bp+6]     ; address/offset
    mov  cl, [bp+8]     ; character byte

    mov  ds, ax
    mov  [si], cl

    pop  ds
    pop  bp
    ret

; ─────────────────────────────────────────────────────────────
; int getChar()
; Baca satu karakter dari keyboard via BIOS interrupt 0x16
; Return: ASCII code di AX
; ─────────────────────────────────────────────────────────────
_getChar:
    push bp
    mov  bp, sp

    xor  ah, ah         ; AH=0x00: tunggu keypress dan baca
    int  0x16           ; BIOS keyboard service
                        ; AL = ASCII character
                        ; AH = scan code (diabaikan)
    xor  ah, ah         ; bersihkan AH agar return value bersih di AX

    pop  bp
    ret
