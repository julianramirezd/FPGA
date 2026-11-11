# docs/respuestas.md — Borrador razonado de las preguntas (citando el código)

Convención: `archivo:línea` abreviado (rutas omitidas cuando son obvias). Las respuestas razonan sobre el diseño; **las que dependen de una medición en placa se marcan `[REQUIERE MEDICIÓN/HARDWARE]`** — este equipo no puede ejecutarlas.

## 2.2 Etapa 1 — RTL

**1. ¿Con qué frecuencia ocurre el flanco de subida de `tick`? ¿Por qué no es cada 125 ms?**

`tick_generator` (`vivado/src/tick_generator.vhd:22-45`) cuenta `(CLK_FREQ_HZ/1000)*HALF_PERIOD_MS` ciclos y **alterna** `tick` una vez por periodo (`tick_reg <= not tick_reg`, líneas 35-38) y al llegar al máximo (`count = COUNT_MAX - 1`). Con 125 MHz y 125 ms de semiperiodo:
`COUNT_MAX = (125_000_000/1000)*125 = 15_625_000` ciclos = 125 ms por semiperiodo.
`tick` tarda 2×125 ms en volver al nivel activo → **flanco ascendente cada 250 ms = 4 Hz**. El 125 ms es el tiempo de *cada nivel* de `tick`, no el periodo del flanco ascendente; por eso la FSM avanza 4 pasos por segundo (coincide con "los LEDs corren" a ~4 pasos/s, guía §2.2). La FSM además detecta solo el flanco ascendente con `tick_prev` (`fsm_controller.vhd:35, 65, 68`).

**2. ¿Qué pasaría si dejas `CLK_FREQ_HZ = 125_000_000` pero el reloj real fuera de 100 MHz?**

`COUNT_MAX` se calcula con el parámetro, no con el reloj real (`tick_generator.vhd:11, 22-24`). Con el reloj real a 100 MHz, los 15_625_000 ciclos de `COUNT_MAX` equivalen a 156.25 ms, así que el semiperiodo crece y el flanco ascendente ocurre cada **312.5 ms (3.2 Hz)**: todo va más lento de lo previsto (LEDs y muestreo de DMA al 80 % de la frecuencia esperada) y no se dispara ningún error de síntesis/simulación porque la relación es solo por parámetro. Si el BD hace que el BRAM/FCLK sea de 100 MHz, el genérico debe fijarse a `100_000_000` (de hecho el BD de la guía lo hace, ver Fase 3 y `vivado/spec/bd_spec.json:108`).

**3. El modo "100" (DMA) existe en la FSM pero no lo puedes activar con dos switches. ¿Por qué?**

En `top_leds.vhd:23` la selección es `mode_s <= '0' & sw`, es decir `mode` solo puede ser `000` (IDLE), `001` (RIGHT), `010` (LEFT) u `011` (VALUE). El valor `100` (DMA) requiere el tercer bit en alto, imposible con `sw[1:0]`. El modo DMA es alcanzable solo cuando `mode` lo escribe la IP AXI-Lite (`RegisterControl_leds`, `slv_reg0[2:0]`, ver guía §2.3/§3) y lo fija el software escribiendo `4` en MODE (`fpga_ctl.c:fsm_set_mode(FSM_FIFO)` / `main.c:36`; modo FIFO=4 en `fpga_ctl.h`).

## 3.1/2.9 Etapa 3 — Block Design (DMA)

**1. ¿Por qué en esta etapa `CLK_FREQ_HZ` pasó de 125 MHz a 100 MHz?**

El reloj del PL ya no viene del oscilador de la placa (125 MHz, usado en Etapa 1 por `top_leds.vhd:27`), sino de la salida `FCLK_CLK0` del Zynq PS configurada a **100 MHz** en el BD (`vivado/spec/bd_spec.json:108` → `CLK_FREQ_HZ = 100_000_000`, `HALF_PERIOD_MS = 125`; confirmado por `vivado/scripts/verify_bd.py` → "CONFIG.FPGA0_PERIPHERAL_FREQMHZ = 100" y "tick_generator_0 … CLK_FREQ_HZ = 100000000"). La síntesis no corrige el parámetro, así que el genérico del `tick_generator_0` debe escribirse a 100 MHz para que el semiperiodo real sea 125 ms. (Preguntas 2.x/3.x de coherencia documentadas en `docs/HALLAZGOS_GUIA.md`.)

**2. La FSM solo consume un dato por flanco de tick. ¿Cuánto tarda en mostrarse el dato 16 en los LEDs?**

Un flanco ascendente de `tick` cada 250 ms (ver pregunta 1) y `fsm_controller` carga `s_axis_tdata[3:0]` solo en el flanco ascendente del tick con modo DMA (`fsm_controller.vhd:68, 91-94`; `s_axis_tready` se activa solo en ese flanco, `fsm_controller.vhd:41`). Con datos en ráfaga 16 palabras: **16 × 250 ms = 4.0 s**. Nota: este es el límite superior controlado por tick; el FIFO puede almacenar datos antes, pero los LEDs solo reflejan 1 palabra por tick. `[REQUIERE MEDICIÓN]` Verificación directa en placa (cronómetro + opción 4) pendiente.

**3. `fifo_generator_1` tiene profundidad 16. ¿Qué pasaría si se enviaran 32 palabras?**

La cadena es `MM2S → fifo_0(16) → axis_broadcaster(NUM_MI=2) → {stream_transform → S2MM, fifo_1(16) → FSM/LEDs}`. El broadcaster no puede atender a una salida si la otra no está lista (propaga el `tready` más lento): si la FSM consume a 1 palabra por 250 ms y llegan 32, `fifo_1` se llena tras 16 palabras y des-aserta `tready` hacia el broadcaster; el broadcaster mantiene a `fifo_0` esperando y se propaga el backpressure hasta el canal MM2S del DMA, que deja de pedir datos. **No hay pérdida de datos mientras el backpressure 96 → handshaking sea correcto; la ráfaga completa simplemente tarda más** (hasta vaciarse el FIFO al ritmo de la FSM). Si se desbordara igualmente (p.ej. FIFO mal configurado sin backpressure), se perderían palabras en la salida hacia FSM, no en la rama de `stream_transform` (que comparte el mismo cuello de botella). `[REQUIERE MEDICIÓN]` Comportamiento real (conteo exacto de pérdidas, saturación de DMASR) pendiente de placa.

## 3.2 Sesión 2 — Bare-metal

**1. ¿Qué ocurre si quitas el `Xil_DCacheInvalidateRange`? Pruébalo y explica.**

Antes de lanzar la DMA la CPU vacía sus líneas sucias con `Xil_DCacheFlushRange` (`main_baremetal.c:230-231` → TX y RX a DDR). Al terminar, la DMA escribió `rx_buffer` **en DDR, no en la caché**; sin `InvalidateRange` (`main_baremetal.c:284`) la CPU puede leer valores viejos residentes en caché y la validación "16/16" mostrará datos incorrectos (p.ej. basura o ceros) aunque la DMA haya funcionado. El patrón correcto: flush antes, invalidate después. `[REQUIERE HARDWARE]` Eliminarlo y comprobar en placa es parte del ejercicio; no se puede ejecutar en este equipo.

**2. ¿Por qué se configura primero S2MM y después MM2S?**

El periférico `stream_transform` consume del broadcaster; `S2MM` es el destino de los datos transformados. Si MM2S transmitiera antes de que S2MM esté armado (DA+LENGTH escritos), los datos de la PL llegan a un canal S2MM parado → FIFO lleno/backpressure o error de DMA. El orden en el código es: reset ambos, limpiar flags, `RUN` ambos, `S2MM_DA`, `S2MM_LENGTH` (líneas 250-254), pausa, `MM2S_SA`, `MM2S_LENGTH` (258-262); escribir LENGTH arranca la transferencia. Así S2MM queda esperando y MM2S solo dispara cuando hay dónde aterrizar los datos. (Misma secuencia en `fpga_ctl.c` líneas ~156-170 y en `main_freertos.c:360-366`.)

**3. `inbyte()` espera con un bucle activo. ¿Qué problema causaría en un sistema con varias tareas?**

`inbyte()` (`main_baremetal.c:86, 115, 351`) bloquea la CPU en un bucle de sondeo: monopoliza el procesador, impide el scheduling de otras tareas y desperdicia potencia. En el diseño FreeRTOS equivalente, `uart_rx` hace sondeo **sin bloqueo** y cede la CPU (`main_freertos.c:107-119`: registra lectura con `XUartPs_IsReceiveData`, `vTaskDelay(1)`) y `cli` espera bloqueada en la cola; un dato perdido se descarta si la cola está llena. Con varias tareas, el sondeo activo de una de ellas degradaría la latencia de todas.

## 3.3 Sesión 2 — FreeRTOS

**1. ¿Por qué `uart_rx` tiene mayor prioridad que `cli`?**

El FIFO del UART es de 64 bytes y a 115200 8N1 llegan ≈ 11.5 bytes/ms; si `cli` (prioritaria más baja, 2) monopolizara la CPU, el FIFO se desbordaría y se perderían caracteres tecleados. `uart_rx` (prioridad 3, `main_freertos.c:524`) drena el FIFO rápido con sondeo no bloqueante; `cli` (2, línea 525) procesa el menú solo cuando hay datos; `heartbeat` (1, línea 526) demuestra que el sistema sigue vivo. Prioridades: `uart_rx (3) > cli (2) > heartbeat (1)` — prioridad de respuesta, no de flujo de datos.

**2. El FIFO del UART es de 64 bytes y a 115200 baudios llegan unos 11.5 bytes por milisegundo. ¿Qué pasaría si `uart_rx` sondeara cada 10 ms?**

Entre sondeos entrarían ~115 bytes, más que el FIFO de 64 → los bytes que llegan cuando el FIFO está lleno se pierden (el registro de estado lo indica, pero el código actual descarta si la cola está llena, `main_freertos.c:114-115`). Resultado: líneas truncadas/corrompidas al teclear rápido, respuestas UART incorrectas y riesgo de cuelgue aparente en `cli`. Con sondeo cada 1 ms (igual al tick de 1000 Hz) caben holgadamente los ~11.5 bytes. `[REQUIERE HARDWARE]` Comprobación empírica pendiente.

**3. ¿Qué ventaja tendría usar interrupciones en lugar de sondeo?**

El UART dispararía IRQ solo cuando hay un dato recibido: latencia acotada e independiente del periodo de tick, CPU libre para dormir o ejecutar otras tareas (mejor para bajo consumo y sistemas multifunción), y sin riesgo de desbordamiento aunque suba la carga. El sondeo actual es simple y suficiente a 115200 8N1 con tick de 1 ms, pero no escala; interrupciones + ring buffer (o `xQueue` desde ISR) es la práctica estándar. Coste: más complejidad (ISR, `XUartPs` con `XUartPs_SetHandler`, descongestión desde IRQ).

## 4.5 Sesión 3 — Linux embebido

**1. ¿Por qué aquí no hace falta `Xil_DCacheFlushRange`?**

Los accesos a los registros y buffers en `fpga_ctl.c` usan `mmap(... O_SYNC)` sobre `/dev/mem` (`fpga_ctl.c:35, 81`). `O_SYNC` fuerza accesos síncronos no cacheables (strongly-ordered/device memory): no se crean copias cacheadas de las escrituras de la CPU ni se leen líneas viejas, por lo que la coherencia con la DMA queda garantizada sin flush/invalidate explícitos. Es la diferencia de modelo frente a bare-metal (`Xil_DCacheFlushRange/InvalidateRange`, `main_baremetal.c:230-231, 284`) y FreeRTOS (`main_freertos.c:340-341, 381`). `[REQUIERE HARDWARE]` Confirmación de comportamiento real pendiente en placa.

**2. Los buffers están en `0x1C000000`. ¿Quién decide que esa zona no la use Linux para otra cosa? (Lee la nota de la sección 5.)**

**Nadie, en la configuración actual**: `/proc/iomem` (con root) muestra `00000000-1fffffff : System RAM`, es decir el kernel considera suya toda el área. La prueba funciona "porque el kernel normalmente no ha usado esas páginas todavía, pero no hay garantía" (guía §5). El mecanismo correcto es un nodo `reserved-memory` con `no-map` en el device tree:

```dts
reserved-memory {
    #address-cells = <1>; #size-cells = <1>; ranges;
    dma_buf: dma_buf@1c000000 {
        reg = <0x1c000000 0x100000>;
        no-map;
    };
};
```

(entregado como `petalinux/overlay/system-user.dtsi`, probar `petalinux/overlay/test_reserved_memory.dts` compilado con `dtc`). Con `no-map` el kernel excluye esa región de su asignación dinámica y la reserva para la PL. Además, tras aplicar el reserved-memory, la app sigue funcionando porque las direcciones físicas TX/RX (`fpga_ctl.h` `TX_PHYS/RX_PHYS`) permanecen en la zona excluida y son las mismas que usa `mmap` y el DMA. `[REQUIERE HARDWARE]` Confirmar `/proc/iomem` y estabilidad con memoria llena pendiente.

**3. Resume en una tabla qué cambió entre bare-metal, FreeRTOS y Linux para: acceso a registros, caché, memoria DMA y carga del bitstream.**

| Aspecto | Bare-metal (`main_baremetal.c`) | FreeRTOS (`main_freertos.c`) | Linux (`fpga_ctl.c`) |
|---|---|---|---|
| **Acceso a registros** | Direcciones físicas fijas; `Xil_Out32` (`main_baremetal.c:61-71`) | Ídem (`main_freertos.c` mismo patrón) | `mmap` sobre `/dev/mem` + `O_SYNC` a direcciones físicas `0x43C00000`, `0x40400000`, `0x40410000` (`fpga_ctl.c:27-29, 35, 81`) |
| **Caché** | `Xil_DCacheFlushRange` antes de DMA; `InvalidateRange` después (`main_baremetal.c:230-231, 284`) | Ídem (`main_freertos.c:340-341, 381`) | No hace falta: `O_SYNC` (no cacheable) en `mmap` (`fpga_ctl.c:81`) |
| **Memoria DMA** | Buffers estáticos alineados (`main_baremetal.c:55-56`); direcciones fijas en DDR | Buffers `.bss` estáticos alineados a 32 B (`main_freertos.c:86-87`) | Buffers fijos `TX_PHYS=0x1C000000`, `RX_PHYS=0x1C001000`, `mmap` de 4 KB (`fpga_ctl.h`, `fpga_ctl.c:92-96`); reserved-memory recomendado (§5 de la guía, `system-user.dtsi`) |
| **Carga del bitstream** | Fuera de la app: Hardware Manager (Vivado) / FSBL antes del programa | Ídem | En runtime desde Linux: `pl_load()` copia el `.bin` a `/lib/firmware/` y escribe `/sys/class/fpga_manager/fpga0/{flags,firmware}` + configura `FCLK0` vía SLCR (`pl_load`, `pl_clock_init` en `fpga_ctl.c`); overlays con `mi_diseno.dts` (`firmware-name`, target-path `/fpga-full`) |

## Resumen de dependencias de medición (marcadas)

Las siguientes preguntas **no pueden cerrarse sin placa/medición**: 3.2-Q1 (probar invalidate en hardware), 3.2-Q3 (efecto en carga real), 3.3-Q2 (FIFO desbordamiento empírico), 2.x-Etapa 3 Q2 (cronómetro del dato 16) y Q3 (saturación FIFO), 4.5-Q1 (O_SYNC real) y Q2 (`/proc/iomem`). Se contestaron por razonamiento + código; los valores y comportamientos exactos deben confirmarse siguiendo `docs/CHECKLIST_ESTUDIANTE.md` y anotando resultados en `docs/ESTADO.md`/`docs/HALLAZGOS_GUIA.md`.
