#ifndef TASK_H
#define TASK_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de FreeRTOS ni AMD */
#include "FreeRTOS.h"

typedef void * TaskHandle_t;

static inline BaseType_t xTaskCreate(TaskFunction_t pxTaskCode,
                                     const char * const pcName,
                                     const uint16_t usStackDepth,
                                     void * const pvParameters,
                                     UBaseType_t uxPriority,
                                     TaskHandle_t * const pxCreatedTask) {
    (void)pxTaskCode;
    (void)pcName;
    (void)usStackDepth;
    (void)pvParameters;
    (void)uxPriority;
    (void)pxCreatedTask;
    return pdPASS;
}

static inline void vTaskDelay(const TickType_t xTicksToDelay) {
    (void)xTicksToDelay;
}

static inline void vTaskStartScheduler(void) {
}

static inline TickType_t xTaskGetTickCount(void) {
    return 0;
}

#endif
