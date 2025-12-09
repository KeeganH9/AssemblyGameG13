.psx
.create "graphics.exe", 0

; --- PS-X EXE HEADER ---
.org 0x00
.ascii "PS-X EXE"
.skip 8
.org 0x10
.word 0x80010000
.org 0x18
.word 0x80010000
.org 0x1C
.word 0
.org 0x30
.word 0x801FFFF0
.org 0x34
.word 0
.org 0x800

; --- start ---
.area 0x10000, 0x80010000 

; --- register alias (i previously has an error on the parameters & used Gemini to fix this) --
zero equ r0
t0   equ r8
t1   equ r9
t2   equ r10
t3   equ r11
t4   equ r12
t7   equ r15
s0   equ r16
s1   equ r17
t8   equ r24
t9   equ r25
gp   equ r28
sp   equ r29
ra   equ r31

; --- constants ---
GP0         equ 0x1F801810
GP1         equ 0x1F801814
SHP_RECT    equ 0x60000000
COL_WHT     equ 0x00FFFFFF
COL_BLK     equ 0x00000000
COL_BLU     equ 0x00FF0000

Start:
    ; --- GPU ---
    la      t0, GP1
    li      t1, 0x00000000  ; Reset 
    sw      t1, 0(t0)
    li      t1, 0x03000000  ; Display
    sw      t1, 0(t0)
    li      t1, 0x08000000  ; Setup Display Mode
    sw      t1, 0(t0)

    ; --- variables ---
    li      s0, 150         ; Player X
    li      s1, 100         ; Player Y

MainLoop:
    la      t0, GP0

    ; --- background ---
    jal     WaitGPU
    li      t2, 0x02FFFFFF  ; white
    sw      t2, 0(t0)
    li      t2, 0           ; XY = 0,0
    sw      t2, 0(t0)
    li      t2, 0x00F00140  ; size = 320x240
    sw      t2, 0(t0)

    ; --- for platforms ---
    jal     WaitGPU
    li      t2, SHP_RECT | COL_BLK
    sw      t2, 0(t0)
    li      t2, 0x00B40032  ; Y=180, X=50
    sw      t2, 0(t0)
    li      t2, 0x000A00C8  ; H=10, W=200
    sw      t2, 0(t0)

    ; --- player ---
    jal     WaitGPU
    li      t2, SHP_RECT | COL_BLU
    sw      t2, 0(t0)
    
    ; coordInates: (Y << 16) | X
    sll     t3, s1, 16
    or      t3, t3, s0
    sw      t3, 0(t0)
    
    li      t2, 0x00100010  ; 16x16
    sw      t2, 0(t0)

    ; --- animate ---
    addiu   s0, s0, 1       ; moves right
    li      t4, 300
    blt     s0, t4, NoReset
    nop
    li      s0, 0           ; Reset
    
NoReset:
    j       MainLoop
    nop

; GPU subroutine

WaitGPU:
    la      t8, GP1         ; LOAD ADDRESS of stat port
    
WaitLoop:
    lw      t9, 0(t8)       ; read status
    nop
    
    ; bit 28 --> 0
    srl     t9, t9, 28      
    
    andi    t9, t9, 1       
    
    beq     t9, zero, WaitLoop ; If 0 (Busy), continue
    nop
    
    jr      ra
    nop

.endarea
.close