#include <stdio.h>
#include <stdint.h>
#include <assert.h>

/*
 * Función pura de transformación implementada en stream_transform (RTL) y software:
 * Si x es impar: x + 5
 * Si x es par:   x - 2 (aritmética de 32 bits sin signo)
 */
static inline uint32_t transform_expected(uint32_t x) {
    return (x & 1U) ? (x + 5U) : (x - 2U);
}

/*
 * Función de verificación de buffer DMA (16 palabras)
 */
static int verify_dma_transfer(const uint32_t *tx, const uint32_t *rx, uint32_t count) {
    uint32_t correct = 0;
    for (uint32_t i = 0; i < count; i++) {
        uint32_t exp = transform_expected(tx[i]);
        if (rx[i] == exp) {
            correct++;
        } else {
            printf("  [MISMATCH] Indice %u: TX=%u, RX=%u, Esperado=%u\n",
                   (unsigned int)i, (unsigned int)tx[i], (unsigned int)rx[i], (unsigned int)exp);
        }
    }
    return correct;
}

int main(void) {
    printf("[*] Iniciando prueba unitaria de algoritmo matemático (x+5 / x-2) y conteo 16/16...\n");

    // 1. Casos de borde elementales especificados en la guía e instrucciones
    printf("--- 1. Pruebas de casos borde elementales ---\n");
    assert(transform_expected(0U) == 4294967294U); // 0 - 2 en uint32_t = 0xFFFFFFFE
    printf("  [PASS] x=0  -> %u (0x%08X)\n", transform_expected(0U), transform_expected(0U));

    assert(transform_expected(1U) == 6U);          // 1 + 5 = 6
    printf("  [PASS] x=1  -> %u\n", transform_expected(1U));

    assert(transform_expected(2U) == 0U);          // 2 - 2 = 0
    printf("  [PASS] x=2  -> %u\n", transform_expected(2U));

    assert(transform_expected(3U) == 8U);          // 3 + 5 = 8
    printf("  [PASS] x=3  -> %u\n", transform_expected(3U));

    // Casos borde en los extremos del rango uint32_t (0xFFFFFFFF y 0xFFFFFFFE)
    assert(transform_expected(0xFFFFFFFFU) == 4U);  // Max impar: (2^32 - 1) + 5 = 4 (wrap-around)
    printf("  [PASS] x=0xFFFFFFFF -> %u (desbordamiento superior)\n", transform_expected(0xFFFFFFFFU));

    assert(transform_expected(0xFFFFFFFEU) == 4294967292U); // Max par: 0xFFFFFFFE - 2
    printf("  [PASS] x=0xFFFFFFFE -> %u\n", transform_expected(0xFFFFFFFEU));

    // 2. Simulación de transferencia DMA con 16 valores consecutivos (0 a 15)
    printf("\n--- 2. Simulación de transferencia DMA de 16 palabras (0..15) ---\n");
    uint32_t tx_buf[16];
    uint32_t rx_buf[16];

    for (uint32_t i = 0; i < 16; i++) {
        tx_buf[i] = i;
        rx_buf[i] = transform_expected(i); // Simula la respuesta exacta de la PL
    }

    int score = verify_dma_transfer(tx_buf, rx_buf, 16);
    printf("  Resultado verificación: %d/16 correctos.\n", score);
    assert(score == 16);

    // 3. Test de robustez: Inyectar 3 errores para verificar que el contador no dé falsos positivos
    printf("\n--- 3. Prueba de detección de errores (inyección controlada) ---\n");
    rx_buf[2]  = 999;
    rx_buf[7]  = 888;
    rx_buf[15] = 777;
    int corrupt_score = verify_dma_transfer(tx_buf, rx_buf, 16);
    printf("  Resultado con 3 errores inyectados: %d/16 correctos.\n", corrupt_score);
    assert(corrupt_score == 13);

    printf("\n[ÉXITO] Todas las pruebas unitarias del algoritmo matemático pasaron satisfactoriamente.\n");
    return 0;
}
