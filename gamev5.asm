.psx               ; assemble for PlayStation (armips)
.create "Gamev5.exe", 0x80010000-0x800

.org 0x80010000-0x800
.db "PS-X EXE"
.dw 0,0
.dw 0x80010000
.dw 0xFFFFFFFF
.dw 0x80010000
.dw CodeEnd-CodeStart
.dw 0,0,0,0
.dw 0x801FFF00

.org 0x80010000
CodeStart:

main:
    jal  InitPad
    nop

    ; init player position
    la   $t0, PlayerX
    li   $t1, 120        ; start on first platform
    sw   $t1, 0($t0)
    la   $t0, PlayerY
    li   $t1, 0
    sw   $t1, 0($t0)

    ; init velocities
    la   $t0, PlayerVX
    sw   $zero, 0($t0)
    la   $t0, PlayerVY
    sw   $zero, 0($t0)

GameLoop:
    ; input
    jal  ReadInput
    nop
    move $t0, $v0
    move $t1, $v1
    la   $t2, JumpPress
    sw   $t1, 0($t2)

    ; horizontal movement
    la   $t3, PlayerVX
    sw   $zero, 0($t3)
    andi $t4, $t0, 1
    beq  $t4, $zero, CheckRight
    nop
    li   $t5, -3
    sw   $t5, 0($t3)
CheckRight:
    andi $t4, $t0, 2
    beq  $t4, $zero, HorzDone
    nop
    li   $t5, 3
    sw   $t5, 0($t3)
HorzDone:

    ; vertical movement
    la   $t4, PlayerY
    lw   $t5, 0($t4)
    nop
    la   $t6, PlayerVY
    lw   $t7, 0($t6)
    nop

    ; clamp to ground if y >= 220
    li   $t8, 220
    slt  $t9, $t5, $t8
    beq  $t9, $zero, ClampGround
    nop
    j    AfterClamp
    nop
ClampGround:
    li   $t5, 220
    sw   $t5, 0($t4)
    move $t7, $zero
    sw   $t7, 0($t6)
AfterClamp:

    lw   $t5, 0($t4)
    nop
    lw   $t7, 0($t6)
    nop

    li   $t8, 220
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

    ; jump
    la   $t0, JumpPress
    lw   $t1, 0($t0)
    nop
    andi $t2, $t1, 4
    beq  $t2, $zero, NoJump
    nop
    beq  $t9, $zero, NoJump
    nop
    li   $t7, -12
    sw   $t7, 0($t6)
NoJump:

    ; gravity
    lw   $t7, 0($t6)
    nop
    addi $t7, $t7, 1
    sw   $t7, 0($t6)
    lw   $t7, 0($t6)
    nop

    ; --------------------------------------------------------
    ; integrate velocities → positions + clamp + right-reset
    ; --------------------------------------------------------
    ; x += vx
    la   $t1, PlayerVX
    lw   $t2, 0($t1)
    nop
    la   $t3, PlayerX
    lw   $t4, 0($t3)
    nop
    add  $t4, $t4, $t2

    ; Horizontal clamp 0..304
    li   $t5, 0
    slt  $t6, $t4, $t5
    bne  $t6, $zero, ClampLeft
    nop
    j    CheckRightEdge
    nop
ClampLeft:
    li   $t4, 0
CheckRightEdge:
    li   $t5, 304
    slt  $t6, $t5, $t4
    bne  $t6, $zero, ClampRight
    nop
    j    SetX
    nop
ClampRight:
    li   $t4, 304
SetX:
    sw   $t4, 0($t3)

    ; If player reached the right side (304) -> reset player + timer + input state
    li   $t5, 304
    beq  $t4, $t5, ReachedRight
    nop
    j    ContinuePhysics
    nop

ReachedRight:
    ; reset player position
    la   $t8, PlayerX
    li   $t9, 120
    sw   $t9, 0($t8)
    la   $t8, PlayerY
    li   $t9, 50
    sw   $t9, 0($t8)

    ; reset velocities
    la   $t8, PlayerVX
    sw   $zero, 0($t8)
    la   $t8, PlayerVY
    sw   $zero, 0($t8)

    ; reset timer
    la   $t8, TimerFrames
    sw   $zero, 0($t8)
    la   $t8, TimerSeconds
    sw   $zero, 0($t8)
    la   $t8, TimerMinutes
    sw   $zero, 0($t8)

    ; reset previous/input edge state so the player doesn't immediately jump
    la   $t8, PrevButtons
    sw   $zero, 0($t8)
    la   $t8, JumpPress
    sw   $zero, 0($t8)

    j    ContinuePhysics
    nop

ContinuePhysics:
    ; y += vy
    la   $t4, PlayerY
    lw   $t5, 0($t4)
    nop
    add  $t5, $t5, $t7
    sw   $t5, 0($t4)

    ; ------------------------
    ; PLATFORM CHECK
    ; ------------------------
    la   $t0, PlayerX
    lw   $t1, 0($t0)           ; t1 = PlayerX

    li   $t4, 0                ; index = 0
    la   $t5, NumPlatforms
    lw   $t6, 0($t5)           ; t6 = number of platforms
    li   $t7, 0                ; found = 0

PlatformLoop:
    beq  $t4, $t6, CheckFall   ; if index == NumPlatforms -> fell
    nop

    sll  $t8, $t4, 2           ; index * 4 (word size)

    la   $s0, PlatformXStart
    add  $s0, $s0, $t8
    lw   $s1, 0($s0)           ; start X

    la   $s2, PlatformXEnd
    add  $s2, $s2, $t8
    lw   $s3, 0($s2)           ; end X

    la   $s4, PlatformY
    add  $s4, $s4, $t8
    lw   $s5, 0($s4)           ; platform Y

    ; check if PlayerX is within this platform
    slt  $s6, $t1, $s1          ; PlayerX < start
    bne  $s6, $zero, NextPlatform
    nop
    slt  $s6, $s3, $t1          ; PlayerX > end
    bne  $s6, $zero, NextPlatform
    nop

    ; Player is on this platform
    la   $t2, PlayerY
    sw   $s5, 0($t2)
    li   $t7, 1                 ; found = 1
    j    PlatformDone
NextPlatform:
    addi $t4, $t4, 1
    j    PlatformLoop
    nop

PlatformDone:
    beq  $t7, $zero, CheckFall  ; if not on any platform -> fall
    nop
    j    PhysicsDone
    nop

CheckFall:
    ; fell off platforms -> reset player
    la   $t0, PlayerX
    li   $t1, 100               ; spawn on first platform
    sw   $t1, 0($t0)
    la   $t0, PlayerY
    li   $t1, 100
    sw   $t1, 0($t0)
    la   $t0, PlayerVX
    sw   $zero, 0($t0)
    la   $t0, PlayerVY
    sw   $zero, 0($t0)

PhysicsDone:
    jal  UpdateTimer
    nop
    jal  DrawPlayer
    nop

    ; delay
    li   $t0, 50000
DelayLoop:
    addi $t0, $t0, -1
    bne  $t0, $zero, DelayLoop
    nop

    j    GameLoop
    nop





; -------------------- BIOS & Input routines (unchanged) --------------------
InitPad:
    addiu $sp, $sp, -16
    sw    $ra, 12($sp)
    la   $a0, PadBuf1
    li   $a1, 0x22
    la   $a2, PadBuf2
    li   $a3, 0x22
    li   $t1, 0x12
    jal   0xB0
    nop
    li   $t1, 0x13
    jal   0xB0
    nop
    la   $t0, PadBuf1
    li   $t2, 0xFF
    sb   $t2, 0($t0)
    la   $t0, PadBuf2
    sb   $t2, 0($t0)
    lw   $ra, 12($sp)
    addiu $sp, $sp, 16
    jr   $ra
    nop

ReadInput:
    la   $t0, PadBuf1
    lb   $t1, 0($t0)
    li   $t2, 0xFF
    beq  $t1, $t2, NoPad
    nop
    lhu  $t2, 2($t0)
    li   $v0, 0
    andi $t3, $t2, 0x80
    bne  $t3, $zero, SkipLeft
    nop
    ori  $v0, $v0, 1
SkipLeft:
    andi $t3, $t2, 0x20
    bne  $t3, $zero, SkipRight
    nop
    ori  $v0, $v0, 2
SkipRight:
    andi $t3, $t2, 0x10
    bne  $t3, $zero, SkipJump
    nop
    ori  $v0, $v0, 4
SkipJump:
    la   $t4, PrevButtons
    lw   $t5, 0($t4)
    nop
    nor  $t6, $t5, $zero
    and  $v1, $v0, $t6
    sw   $v0, 0($t4)
    jr   $ra
    nop
NoPad:
    move $v0, $zero
    move $v1, $zero
    jr   $ra
    nop

UpdateTimer:
    la   $t0, TimerFrames
    lw   $t1, 0($t0)
    nop
    addi $t1, $t1, 1
    sw   $t1, 0($t0)
    li   $t2, 60
    slt  $t3, $t1, $t2
    bne  $t3, $zero, UT_Done
    nop
    sw   $zero, 0($t0)
    la   $t3, TimerSeconds
    lw   $t4, 0($t3)
    nop
    addi $t4, $t4, 1
    sw   $t4, 0($t3)
    li   $t5, 60
    slt  $t6, $t4, $t5
    bne  $t6, $zero, UT_Done
    nop
    sw   $zero, 0($t3)
    la   $t6, TimerMinutes
    lw   $t7, 0($t6)
    nop
    addi $t7, $t7, 1
    sw   $t7, 0($t6)
UT_Done:
    jr   $ra
    nop

DrawTimerBar:
    li   $t0, 0x1F801810
    li   $t1, 0x60FFFFFF
    sw   $t1, 0($t0)
    li   $t2, 4
    li   $t3, 8
    sll  $t3, $t3, 16
    or   $t3, $t3, $t2
    sw   $t3, 0($t0)
    la   $t4, TimerSeconds
    lw   $t5, 0($t4)
    nop
    li   $t6, 59
    slt  $t7, $t5, $t6
    bne  $t7, $zero, SecOK
    nop
    li   $t5, 59
SecOK:
    sll  $t5, $t5, 2
    addi $t5, $t5, 8
    li   $t6, (4 << 16)
    or   $t6, $t6, $t5
    sw   $t6, 0($t0)
    jr   $ra
    nop

DrawPlayer:
    addiu $sp, $sp, -16
    sw    $ra, 12($sp)
    li   $t0, 0x1F801810
    li   $t1, 0x02080808
    sw   $t1, 0($t0)
    li   $t1, 0x00000000
    sw   $t1, 0($t0)
    li   $t1, (240 << 16) | 320
    sw   $t1, 0($t0)
    li   $t1, 0x6000C000
    sw   $t1, 0($t0)
    li   $t2, 220
    sll  $t2, $t2, 16
    sw   $t2, 0($t0)
    li   $t1, (16 << 16) | 320
    sw   $t1, 0($t0)
    la   $t3, PlayerX
    lw   $t4, 0($t3)
    nop
    la   $t5, PlayerY
    lw   $t6, 0($t5)
    nop
    li   $t1, 0x60FFFFFF
    sw   $t1, 0($t0)
    sll  $t6, $t6, 16
    andi $t4, $t4, 0xFFFF
    or   $t1, $t6, $t4
    sw   $t1, 0($t0)
    li   $t1, (16 << 16) | 16
    sw   $t1, 0($t0)
    jal  DrawTimerBar
    nop
    lw   $ra, 12($sp)
    addiu $sp, $sp, 16
    jr   $ra
    nop

; -------------------- Variables --------------------
PlayerX:       .word 120
PlayerY:       .word 0
PlayerVX:      .word 0
PlayerVY:      .word 0

TimerFrames:   .word 0
TimerSeconds:  .word 0
TimerMinutes:  .word 0

PadBuf1:       .word 0,0,0,0,0,0,0,0,0
PadBuf2:       .word 0,0,0,0,0,0,0,0,0,0
PrevButtons:   .word 0
JumpPress:     .word 0

; -------------------- Platform definitions --------------------
NumPlatforms:    .word 3                 ; number of platforms
PlatformXStart:  .word 80, 160, 240      ; start X positions
PlatformXEnd:    .word 140, 220, 320     ; end X positions
PlatformY:       .word 100, 100, 100     ; all platforms at y = 100


CodeEnd:
.close