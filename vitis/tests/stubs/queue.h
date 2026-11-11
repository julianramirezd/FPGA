#ifndef QUEUE_H
#define QUEUE_H

/* Stub propio para verificación sintáctica, no es cabecera oficial de FreeRTOS ni AMD */
#include "FreeRTOS.h"

typedef void * QueueHandle_t;

static inline QueueHandle_t xQueueCreate(const UBaseType_t uxQueueLength,
                                         const UBaseType_t uxItemSize) {
    (void)uxQueueLength;
    (void)uxItemSize;
    static int dummy = 1;
    return (QueueHandle_t)&dummy;
}

static inline BaseType_t xQueueSend(QueueHandle_t xQueue,
                                    const void * const pvItemToQueue,
                                    TickType_t xTicksToWait) {
    (void)xQueue;
    (void)pvItemToQueue;
    (void)xTicksToWait;
    return pdPASS;
}

static inline BaseType_t xQueueReceive(QueueHandle_t xQueue,
                                       void * const pvBuffer,
                                       TickType_t xTicksToWait) {
    (void)xQueue;
    (void)pvBuffer;
    (void)xTicksToWait;
    return pdFALSE;
}

static inline UBaseType_t uxQueueMessagesWaiting(const QueueHandle_t xQueue) {
    (void)xQueue;
    return 0;
}

#endif
