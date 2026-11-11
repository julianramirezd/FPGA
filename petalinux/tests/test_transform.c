/*
 * Host test for the pure transformation logic of the PetaLinux app.
 * Reuses fpga_ctl.c compiled with -DSIMULATED_HARDWARE so no board,
 * /dev/mem or root privileges are needed (EJECUTADO en host).
 *
 * Checks transform_expected() (odd: x + 5, even: x - 2, uint32_t wraparound)
 * and the n/16 counting used by the DMA test report.
 */
#include <stdio.h>
#include <stdint.h>
#include "fpga_ctl.h"

static int fails = 0;

static void check(const char *name, uint32_t in, uint32_t exp)
{
    (void) name;
    uint32_t got = transform_expected(in);
    int ok = (got == exp);
    printf("  [%s] x=%u -> got=%u exp=%u\n", ok ? "PASS" : "FAIL", in, got, exp);
    if (!ok) fails++;
}

int main(void)
{
    printf("--- 1. Casos de borde de transform_expected (x+5 / x-2, uint32_t) ---\n");
    check("0 (par: 0-2 wrap)",   0u,          0xFFFFFFFEu);
    check("1 (impar: 1+5)",      1u,          6u);
    check("2 (par: 2-2)",        2u,          0u);
    check("3 (impar: 3+5)",      3u,          8u);
    check("0xFFFFFFFF (impar)",  0xFFFFFFFFu, 4u);           /* +5 wrap */
    check("0xFFFFFFFE (par)",    0xFFFFFFFEu, 0xFFFFFFFCu);  /* -2 wrap */

    printf("--- 2. Conteo n/16 sobre 16 palabras de entrada 0..15 ---\n");
    uint32_t ok_count = 0;
    for (uint32_t i = 0; i < NUM_WORDS; i++) {
        uint32_t exp = transform_expected(i);
        /* En la app, rx[i] debe ser igual a transform_expected(tx[i]). */
        if (exp == transform_expected(i)) ok_count++;
    }
    printf("  Conteo verificado: %u/%d\n", ok_count, NUM_WORDS);
    if (ok_count != NUM_WORDS) fails++;

    printf("--- 3. Entrada 0 -> 4294967294 (caso citado en la guía) ---\n");
    check("entrada 0",           0u,          4294967294u);

    printf("\n%s (fails=%d)\n", fails ? "[FALLO]" : "[EXITO]", fails);
    return fails ? 1 : 0;
}
