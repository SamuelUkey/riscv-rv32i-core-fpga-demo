/* start.S - Minimal startup for RV32I bare-metal demo */

    .section .init
    .globl _start
_start:
    /* Set up stack pointer */
    la      sp, __stack_top

    /* Copy .data from ROM to RAM */
    la      t0, __data_load
    la      t1, __data_start
    la      t2, __data_end
1:
    bgeu    t1, t2, 2f
    lw      t3, 0(t0)
    sw      t3, 0(t1)
    addi    t0, t0, 4
    addi    t1, t1, 4
    j       1b
2:

    /* Zero .bss */
    la      t0, __bss_start
    la      t1, __bss_end
3:
    bgeu    t0, t1, 4f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       3b
4:

    /* Call main */
    call    main

    /* If main returns, signal halt by writing 0xDEAD0001 to GPIO and ebreak */
    li      t0, 0x40000000
    li      t1, 0xDEAD0001
    sw      t1, 0(t0)
    ebreak

    /* Trap loop */
hang:
    j       hang
