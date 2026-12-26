/*
 * main.c - Bare-metal LED demo for the RV32I SoC
 *
 * Memory-mapped peripherals:
 *   GPIO_OUT  @ 0x40000000  (write: drives LEDs)
 *   GPIO_IN   @ 0x40000004  (read:  switches/buttons)
 *   CYCLES_LO @ 0x40000010  (read:  cycle counter)
 */

#include <stdint.h>

#define GPIO_OUT   (*(volatile uint32_t *)0x40000000u)
#define GPIO_IN    (*(volatile uint32_t *)0x40000004u)
#define CYCLES_LO  (*(volatile uint32_t *)0x40000010u)

static void delay_cycles(uint32_t cycles) {
    uint32_t start = CYCLES_LO;
    while ((uint32_t)(CYCLES_LO - start) < cycles) {
        /* spin */
    }
}

/* Simple software delay (works even if cycle counter is not used) */
static void delay_loop(volatile uint32_t count) {
    while (count--) {
        __asm__ volatile("nop");
    }
}

static uint32_t fib_next(uint32_t a, uint32_t b) {
    return a + b;
}

int main(void) {
    uint32_t a = 0;
    uint32_t b = 1;
    uint32_t pattern = 1;

    /* Blink / pattern demo */
    for (int i = 0; i < 20; i++) {
        /* Mix Fibonacci into the LED pattern */
        uint32_t f = fib_next(a, b);
        a = b;
        b = f;

        /* Show lower 16 bits on LEDs; toggle top bits as a heartbeat */
        pattern = (f & 0xFFFFu) ^ ((uint32_t)i << 16);
        GPIO_OUT = pattern;

        /* Delay: use cycle counter if running on SoC, also works in sim */
        delay_loop(2000);
    }

    /* Walking-ones pattern */
    pattern = 1;
    for (int i = 0; i < 16; i++) {
        GPIO_OUT = pattern;
        pattern <<= 1;
        delay_loop(1500);
    }

    /* Final value and halt signal */
    GPIO_OUT = 0xCAFE0000u | (b & 0xFFFFu);

    /* Small pause so testbench can observe final value */
    delay_cycles(200);

    /* Signal end of program to the testbench/core:
     * write a magic value then execute ebreak (core halts on ebreak). */
    GPIO_OUT = 0xDEAD0000u;
    __asm__ volatile("ebreak");

    /* Should never reach here */
    while (1) {
        GPIO_OUT = 0xBADC0DEu;
    }

    return 0;
}
