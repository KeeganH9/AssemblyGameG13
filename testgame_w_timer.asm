.psx               ; assemble for PlayStation (armips)
.create "TESTGAME.exe", 0x80010000-0x800

.org 0x80010000-0x800
.db "PS-X EXE"
.dw 0,0
.dw 0x80010000          ; PC
.dw 0xFFFFFFFF          ; GP (do not set)
.dw 0x80010000          ; load address
.dw CodeEnd-CodeStart   ; program length (code + data)
.dw 0,0,0,0
.dw 0x801FFF00          ; SP (BIOS sets SP before jumping here)

.org 0x80010000
CodeStart:

; ============================================================
; Simple platformer using real pad input
; W  -> jump   (D-pad UP)
; A  -> left   (D-pad LEFT)
; D  -> right  (D-pad RIGHT)
; Plus: frame-based timer bar at top of screen.
; ============================================================

main:
    ; --- init controller (BIOS InitPAD2 / StartPAD2) ---
    jal  InitPad
    nop

    ; --- init player position ---
    la   $t0, PlayerX
    li   $t1, 160          ; center-ish
    sw   $t1, 0($t0)

    la   $t0, PlayerY
    li   $t1, 180          ; a bit above ground
    sw   $t1, 0($t0)

    ; --- init velocities ---
    la   $t0, PlayerVX
    sw   $zero, 0($t0)

    la   $t0, PlayerVY
    sw   $zero, 0($t0)

GameLoop:
    ; --------------------------------------------------------
    ; 1) Input (real pad)
    ; --------------------------------------------------------
    jal  ReadInput
    nop
    move $t0, $v0          ; current flags
    move $t1, $v1          ; new-press flags

    ; store new-press flags so physics can use them
    la   $t2, JumpPress
    sw   $t1, 0($t2)

    ; --------------------------------------------------------
    ; 2) Horizontal movement
    ; --------------------------------------------------------
    la   $t3, PlayerVX
    sw   $zero, 0($t3)     ; vx = 0 default

    ; left? (bit0)
    andi $t4, $t0, 1
    beq  $t4, $zero, CheckRight
    nop
    li   $t5, -3           ; MOVE_SPEED = -3
    sw   $t5, 0($t3)

CheckRight:
    ; right? (bit1)
    andi $t4, $t0, 2
    beq  $t4, $zero, HorzDone
    nop
    li   $t5, 3
    sw   $t5, 0($t3)

HorzDone:
    ; --------------------------------------------------------
    ; 3) Vertical movement (gravity + jump + ground)
    ; --------------------------------------------------------
    la   $t4, PlayerY
    lw   $t5, 0($t4)       ; y
    nop

    la   $t6, PlayerVY
    lw   $t7, 0($t6)       ; vy
    nop

    ; clamp to ground if y >= 200
    li   $t8, 200          ; GROUND_Y
    slt  $t9, $t5, $t8     ; t9 = (y < 200)
    beq  $t9, $zero, ClampGround
    nop
    j    AfterClamp
    nop

ClampGround:
    li   $t5, 200
    sw   $t5, 0($t4)
    move $t7, $zero
    sw   $t7, 0($t6)

AfterClamp:
    lw   $t5, 0($t4)
    nop
    lw   $t7, 0($t6)
    nop

    ; onGround = (y == 200)
    li   $t8, 200
    beq  $t5, $t8, OnGround
    nop
    j    NotGround
    nop

OnGround:
    li   $t9, 1
    j    GroundDone
    nop

NotGround:
    move $t9, $zero

GroundDone:
    ; --------------------------------------------------------
    ; Jump: only when jump was JUST pressed this frame
    ;       and we are on the ground.
    ; new-press flags are in JumpPress, bit2 = jump
    ; --------------------------------------------------------
    la   $t0, JumpPress
    lw   $t1, 0($t0)
    nop
    andi $t2, $t1, 4         ; bit2?
    beq  $t2, $zero, NoJump
    nop
    beq  $t9, $zero, NoJump  ; not on ground -> can't jump
    nop
    li   $t7, -12            ; initial jump velocity
    sw   $t7, 0($t6)

NoJump:
    ; gravity: vy += 1
    lw   $t7, 0($t6)
    nop
    addi $t7, $t7, 1
    sw   $t7, 0($t6)

    lw   $t7, 0($t6)
    nop

    ; --------------------------------------------------------
    ; 4) Integrate velocities → positions
    ; --------------------------------------------------------
    ; x += vx
    la   $t1, PlayerVX
    lw   $t2, 0($t1)
    nop
    la   $t3, PlayerX
    lw   $t4, 0($t3)
    nop
    add  $t4, $t4, $t2
    sw   $t4, 0($t3)

    ; y += vy
    la   $t4, PlayerY
    lw   $t5, 0($t4)
    nop
    add  $t5, $t5, $t7
    sw   $t5, 0($t4)

    ; clamp if below ground
    li   $t8, 200
    slt  $t9, $t5, $t8     ; y < 200 ?
    bne  $t9, $zero, PhysicsDone
    nop
    li   $t5, 200
    sw   $t5, 0($t4)
    move $t7, $zero
    sw   $t7, 0($t6)

PhysicsDone:
    ; --------------------------------------------------------
    ; 5) Update stopwatch timer (frame-based)
    ; --------------------------------------------------------
    jal  UpdateTimer
    nop

    ; --------------------------------------------------------
    ; 6) Draw world + timer bar
    ; --------------------------------------------------------
    jal  DrawPlayer
    nop

    ; --------------------------------------------------------
    ; 7) crude delay
    ; --------------------------------------------------------
    li   $t0, 50000
DelayLoop:
    addi $t0, $t0, -1
    bne  $t0, $zero, DelayLoop
    nop

    j    GameLoop
    nop


; ------------------------------------------------------------
; InitPad
;   Calls BIOS:
;     B(12h) InitPAD2(buf1,22h,buf2,22h)
;     B(13h) StartPAD2()
;   Buffers are PadBuf1/PadBuf2 defined below.
; ------------------------------------------------------------
InitPad:
    addiu $sp, $sp, -16
    sw    $ra, 12($sp)

    ; InitPAD2(buf1,22h,buf2,22h)
    la    $a0, PadBuf1
    li    $a1, 0x22
    la    $a2, PadBuf2
    li    $a3, 0x22
    li    $t1, 0x12          ; B(12h)
    jal   0xB0               ; call BIOS B-function table
    nop

    ; StartPAD2()
    li    $t1, 0x13          ; B(13h)
    jal   0xB0
    nop

    ; set initial status bytes to FF (recommended by docs)
    la    $t0, PadBuf1
    li    $t2, 0xFF
    sb    $t2, 0($t0)
    la    $t0, PadBuf2
    sb    $t2, 0($t0)

    lw    $ra, 12($sp)
    addiu $sp, $sp, 16
    jr    $ra
    nop


; ------------------------------------------------------------
; ReadInput
;   Reads PadBuf1 and returns:
;     v0: current flags (bit0=left, bit1=right, bit2=jump held)
;     v1: new-press flags (edge detect, 1 only on frame of press)
; ------------------------------------------------------------
ReadInput:
    la   $t0, PadBuf1
    lb   $t1, 0($t0)         ; status
    li   $t2, 0xFF
    beq  $t1, $t2, NoPad     ; timeout / no pad
    nop

    lhu  $t2, 2($t0)         ; raw button bits (active LOW)
    li   $v0, 0

    ; Joypad bit layout (digital):
    ; 0: Select, 1:L3, 2:R3, 3:Start,
    ; 4:Up, 5:Right, 6:Down, 7:Left, ...

    ; LEFT -> our bit0
    andi $t3, $t2, 0x80      ; bit7
    bne  $t3, $zero, SkipLeft
    nop
    ori  $v0, $v0, 1
SkipLeft:

    ; RIGHT -> our bit1
    andi $t3, $t2, 0x20      ; bit5
    bne  $t3, $zero, SkipRight
    nop
    ori  $v0, $v0, 2
SkipRight:

    ; UP -> our bit2 (jump)
    andi $t3, $t2, 0x10      ; bit4
    bne  $t3, $zero, SkipJump
    nop
    ori  $v0, $v0, 4
SkipJump:

    ; edge detection: newPress = curr & ~prev
    la   $t4, PrevButtons
    lw   $t5, 0($t4)         ; prev flags
    nop
    nor  $t6, $t5, $zero     ; ~prev
    and  $v1, $v0, $t6       ; new-press bits
    sw   $v0, 0($t4)         ; save current as prev
    jr   $ra
    nop

NoPad:
    move $v0, $zero
    move $v1, $zero
    jr   $ra
    nop


; ------------------------------------------------------------
; UpdateTimer
;   Simple frame-based stopwatch:
;   ~60 FPS assumed:
;     TimerFrames:  0..59
;     TimerSeconds: 0..59
;     TimerMinutes: increments on wrap
; ------------------------------------------------------------
UpdateTimer:
    ; TimerFrames++
    la   $t0, TimerFrames
    lw   $t1, 0($t0)
    nop
    addi $t1, $t1, 1
    sw   $t1, 0($t0)

    ; if (TimerFrames < 60) return
    li   $t2, 60
    slt  $t3, $t1, $t2      ; t3 = (t1 < 60) ? 1 : 0
    bne  $t3, $zero, UT_Done
    nop

    ; reached 60 → reset frames
    sw   $zero, 0($t0)

    ; TimerSeconds++
    la   $t3, TimerSeconds
    lw   $t4, 0($t3)
    nop
    addi $t4, $t4, 1
    sw   $t4, 0($t3)

    ; if (TimerSeconds < 60) return
    li   $t5, 60
    slt  $t6, $t4, $t5      ; t6 = (t4 < 60) ? 1 : 0
    bne  $t6, $zero, UT_Done
    nop

    ; reached 60 → reset seconds and increment minutes
    sw   $zero, 0($t3)

    la   $t6, TimerMinutes
    lw   $t7, 0($t6)
    nop
    addi $t7, $t7, 1
    sw   $t7, 0($t6)

UT_Done:
    jr   $ra
    nop


; ------------------------------------------------------------
; DrawTimerBar
;   Draws a simple horizontal white bar at the top of the
;   screen whose width depends on TimerSeconds (0..59).
; ------------------------------------------------------------
DrawTimerBar:
    li   $t0, 0x1F801810     ; GP0

    ; color: white, gouraud off, opaque (command 0x60)
    li   $t1, 0x60FFFFFF
    sw   $t1, 0($t0)

    ; position: X=4, Y=8
    li   $t2, 4              ; x
    li   $t3, 8              ; y
    sll  $t3, $t3, 16
    or   $t3, $t3, $t2
    sw   $t3, 0($t0)

    ; width based on seconds (clamped to 59)
    la   $t4, TimerSeconds
    lw   $t5, 0($t4)
    nop
    li   $t6, 59
    slt  $t7, $t5, $t6       ; t7 = (seconds < 59)
    bne  $t7, $zero, SecOK
    nop
    li   $t5, 59
SecOK:
    sll  $t5, $t5, 2         ; width = seconds * 4
    addi $t5, $t5, 8         ; minimum width
    ; height = 4
    li   $t6, (4 << 16)
    or   $t6, $t6, $t5
    sw   $t6, 0($t0)

    jr   $ra
    nop


; ------------------------------------------------------------
; DrawPlayer
;   - clears screen
;   - draws ground at y=200
;   - draws 16x16 white player at (PlayerX, PlayerY)
;   - draws timer bar on top
; ------------------------------------------------------------
DrawPlayer:
    addiu $sp, $sp, -16
    sw    $ra, 12($sp)

    li   $t0, 0x1F801810   ; GP0

    ; Fill screen (command 0x02, dark gray)
    li   $t1, 0x02080808
    sw   $t1, 0($t0)

    li   $t1, 0x00000000   ; top-left (0,0)
    sw   $t1, 0($t0)

    li   $t1, (240 << 16) | 320  ; 320x240
    sw   $t1, 0($t0)

    ; Ground rectangle (green-ish, command 0x60)
    li   $t1, 0x6000C000
    sw   $t1, 0($t0)

    li   $t2, 200          ; Y
    sll  $t2, $t2, 16      ; Y in high 16 bits, X=0
    sw   $t2, 0($t0)

    li   $t1, (16 << 16) | 320   ; height=16, width=320
    sw   $t1, 0($t0)

    ; Player rectangle (white, 16x16, command 0x60)
    la   $t3, PlayerX
    lw   $t4, 0($t3)
    nop
    la   $t5, PlayerY
    lw   $t6, 0($t5)
    nop

    li   $t1, 0x60FFFFFF
    sw   $t1, 0($t0)

    sll  $t6, $t6, 16          ; Y << 16
    andi $t4, $t4, 0xFFFF      ; X in low 16 bits
    or   $t1, $t6, $t4
    sw   $t1, 0($t0)

    li   $t1, (16 << 16) | 16
    sw   $t1, 0($t0)

    ; Draw timer bar HUD
    jal  DrawTimerBar
    nop

    lw   $ra, 12($sp)
    addiu $sp, $sp, 16
    jr   $ra
    nop


; ------------------------------------------------------------
; Variables / buffers
; ------------------------------------------------------------
PlayerX:       .word 0
PlayerY:       .word 0
PlayerVX:      .word 0
PlayerVY:      .word 0

; Timer state (stopwatch)
TimerFrames:   .word 0     ; 0..59
TimerSeconds:  .word 0     ; 0..59
TimerMinutes:  .word 0     ; keeps counting up

; controller state
PadBuf1:       .word 0,0,0,0,0,0,0,0,0   ; >= 0x22 bytes
PadBuf2:       .word 0,0,0,0,0,0,0,0,0
PrevButtons:   .word 0                   ; previous flags (for edge detect)
JumpPress:     .word 0                   ; new-press flags (used by physics)

CodeEnd:
.close
