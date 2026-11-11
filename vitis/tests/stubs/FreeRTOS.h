#ifndef FREERTOS_H
#define FREERTOS_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de FreeRTOS ni AMD */
#include <stdint.h>
#include <stddef.h>

#define configMINIMAL_STACK_SIZE 128U
#define configASSERT(x) ((void)(x))
#define portTICK_PERIOD_MS 1U
#define pdMS_TO_TICKS(ms) ((TickType_t)((ms) / portTICK_PERIOD_MS))
#define portMAX_DELAY 0xFFFFFFFFUL
#define pdTRUE 1
#define pdFALSE 0
#define pdPASS 1
#define pdFAIL 0

typedef uint32_t TickType_t;
typedef long BaseType_t;
typedef unsigned long UBaseType_t;
typedef void (*TaskFunction_t)(void *);

static inline size_t xPortGetFreeHeapSize(void) {
    return 65536;
}

#endif
