    .option norvc
    .option norelax
    .section .text
    .globl _start
_start:
    lui  x1, 0x10000
    addi x2, x0, -91       # low byte 0xa5
    sw   x0, 0(x1)
    sb   x2, 1(x1)
    lbu  x3, 1(x1)
    addi x4, x0, 165
    bne  x3, x4, fail
    lb   x5, 1(x1)
    bne  x5, x2, fail
    lui  x6, 0x20000
    sw   x3, 0(x6)
    ebreak
park:
    jal  x0, park
fail:
    lui  x6, 0x20000
    sw   x0, 0(x6)
    ebreak
    jal  x0, park
