# docs/CAPTURAS_VIVADO.md — Capturas de pantalla en Vivado (IP + Block Design)

Guía práctica para obtener, **en la GUI de Vivado 2022.2 de la VM**, las
capturas que la guía del estudiante deja como `[PENDIENTE-ESTUDIANTE]`.
Todas las capturas son de **pantalla** (no hace falta cámara): son evidencia de
la herramienta, no de la placa.

## 0. Preparación

```bash
ssh pynq-vm
cd ~/FPGA
mkdir -p docs/img/capturas
vivado &
```

En Vivado: **File → Open Project →**
`/home/julian/FPGA/vivado/build_hardware/lab_fsm_hardware.xpr`.

> Si el proyecto ya estaba abierto de una sesión anterior, ciérralo y vuelve a
> abrirlo: el Block Design se regeneró para corregir el mapa de direcciones
> (ver `docs/HALLAZGOS_GUIA.md` #20).

Para capturar la **ventana activa** (diálogo o ventana de Vivado), desde una
terminal de la VM:

```bash
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/NOMBRE.png
```

- `-d 3` da 3 segundos para enfocar la ventana.
- `-w` captura solo la ventana activa; `-f` captura toda la pantalla;
  `-r` permite elegir una región.
- Alternativa manual: tecla **Impr Pant** y guardar.

Antes de capturar, maximiza la ventana de Vivado y comprueba que el texto se
lee (si no, captura solo el panel con `-r`).

---

## 1. Address Editor con las tres direcciones base

1. En el **Flow Navigator**, `IP INTEGRATOR → Open Block Design`.
2. Menú **Window → Address Editor** (aparece como pestaña junto a *Diagram*).
3. Expande `processing_system7_0 → Data` y deja visibles las tres filas.
4. Comprueba que se lee exactamente:

   | Slave | Offset | Range |
   |---|---|---|
   | `RegisterControl_leds_0` (`S00_AXI`) | `0x43C00000` | `64K` |
   | `axi_dma_reception` (`S_AXI_LITE`) | `0x40400000` | `64K` |
   | `axi_dma_transmission` (`S_AXI_LITE`) | `0x40410000` | `64K` |

5. Si una columna no se ve, ensancha la tabla arrastrando los separadores de
   cabecera.
6. Captura la ventana completa de Vivado.

```bash
xfce4-screenshooter -d 3 -f -s ~/FPGA/docs/img/capturas/address_editor.png
```

> Estas direcciones son las de la guía (`guia_estudiante.txt`, tabla del mapa de
> direcciones). Si vieras `0x40000000` en `RegisterControl_leds`, estarías
> abriendo un proyecto generado antes de la corrección: cierra y reabre el
> proyecto.

---

## 2. Diagrama de bloques completo

1. Pestaña **Diagram** del Block Design.
2. Ajusta el zoom para que se vea todo el diseño: **View → Fit to Window**
   (o el botón de la lupa en la barra del diagrama).
3. Opcional: **View → Refresh** para redibujar.
4. Captura la ventana de Vivado (no solo el lienzo), de modo que se vea el
   nombre del diseño `hardware` en la barra de título o en *Sources*.

```bash
xfce4-screenshooter -d 3 -f -s ~/FPGA/docs/img/capturas/block_design_completo.png
```

Debe verse la cadena:
`axi_dma_reception → fifo_generator_0 → axis_broadcaster_0` con una rama a
`stream_transform_0 → axi_dma_transmission` y otra a `fifo_generator_1 →
fsm_controller_0`, además del PS7, el interconnect AXI, `RegisterControl_leds_0`,
`tick_generator_0` y `rgb_led_controller_0`.

---

## 3. DMA de recepción (solo canal MM2S)

1. **Doble clic** en el bloque `axi_dma_reception`.
2. Se abre **Re-customize IP**. Pestaña **IP Configuration**.
3. Debe verse:
   - **Enable Scatter Gather Engine**: desmarcado.
   - **Enable Read Channel**: marcado (MM2S).
   - **Enable Write Channel**: desmarcado (sin S2MM).
   - **Width of Buffer Length Register**: `8`.
   - **Memory Map Data Width**: `32`; **Max Burst Size**: `16`.
4. Captura ese diálogo.

```bash
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/dma_recepcion_mm2s.png
```

5. **Cancel** para cerrar sin cambiar nada.

---

## 4. DMA de transmisión (solo canal S2MM)

Igual que el anterior, pero con el bloque `axi_dma_transmission`:

- **Enable Scatter Gather Engine**: desmarcado.
- **Enable Read Channel**: desmarcado (sin MM2S).
- **Enable Write Channel**: marcado (S2MM).
- **Width of Buffer Length Register**: `8`.

```bash
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/dma_transmision_s2mm.png
```

> Si el diálogo muestra las dos casillas desmarcadas, revisa que abriste el DMA
> correcto: los dos bloques se llaman parecido y solo se diferencian en
> `reception` / `transmission`.

---

## 5. Configuración de los dos FIFO AXI4-Stream

Para cada FIFO (`fifo_generator_0` y `fifo_generator_1`):

1. **Doble clic** en el FIFO → **Re-customize IP**.
2. Pestaña **IP Configuration**. Debe verse:
   - **Interface Type**: `AXI Stream`.
   - **Clocking**: `Common clock`.
   - **TDATA**: `4` bytes (32 bits).
   - **TLAST**: habilitado.
   - **TUSER**: ancho `0`.
   - **Depth**: `16`.
3. Captura el diálogo de cada FIFO (dos imágenes):

```bash
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/fifo_0.png
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/fifo_1.png
```

> Los dos FIFO se configuran igual; si en la tabla de la guía se pide "la
> configuración de los dos FIFO", lo más claro es una captura por FIFO.

---

## 6. AXI4-Stream Broadcaster

1. **Doble clic** en `axis_broadcaster_0` → **Re-customize IP**.
2. Debe verse **Number of Master Interfaces**: `2` (una salida hacia
   `stream_transform_0` y otra hacia `fifo_generator_1`).
3. Captura el diálogo.

```bash
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/axis_broadcaster.png
```

---

## 7. Jerarquía `DataStreamDMA` expandida

> **Importante:** este paso es **opcional** según la guía (paso 12 de la
> Etapa 3). El script reproducible `build_bd.tcl` deja el diagrama **plano**,
> sin agrupar. Si haces el grupo aquí, es solo cosmético: no cambia conexiones,
> direcciones ni el funcionamiento.

1. En el diagrama, selecciona con **Ctrl + clic** estos bloques:
   - `axi_dma_reception`
   - `axi_dma_transmission`
   - `fifo_generator_0`
   - `fifo_generator_1`
   - `axis_broadcaster_0`
   - `stream_transform_0`
   - `axi_mem_intercon`
2. **Clic derecho → Create Hierarchy…**
3. Nombre: `DataStreamDMA`. Aceptar.
4. Pulsa el **`+`** de la esquina del bloque `DataStreamDMA` para expandirlo y
   que se vean los bloques agrupados.
5. **Guardar** (`Ctrl+S`) y **Validate Design** (`F6`).
6. Captura el diagrama con la jerarquía expandida.

```bash
xfce4-screenshooter -d 3 -f -s ~/FPGA/docs/img/capturas/jerarquia_datastreamdma.png
```

> Consecuencia: al guardar, el `.bd` guardado incluye el grupo y Vivado puede
> marcar la implementación como desactualizada (los nombres de jerarquía
> cambian, la conectividad no). El bitstream y el XSA que ya están en `~/FPGA`
> siguen siendo válidos; si necesitas que el XSA se genere exactamente desde
> este `.bd` agrupado, vuelve a lanzar la implementación y exporta el hardware.
> Alternativa: si prefieres que todo coincida con el flujo automático, no
> crees el grupo y marca esta captura como "paso opcional no aplicado",
> adjuntando el diagrama completo del punto 2.

---

## 8. Validate Design sin errores

1. Con el Block Design abierto, pulsa **F6** (o el botón ✓ *Validate Design*,
   o **Tools → Validate Design**).
2. Aparece el diálogo **Validate Design**. Debe decir que la validación fue
   correcta y **no** mostrar errores ni *critical warnings*.
3. Captura ese diálogo.

```bash
xfce4-screenshooter -d 3 -w -s ~/FPGA/docs/img/capturas/validate_design.png
```

> Si el diálogo se cierra solo, vuelve a lanzar F6 y captura durante los
> segundos que está visible; o revisa la pestaña **Tcl Console**, donde queda
> el mensaje de validación correcta.

---

## 9. Insertar las imágenes en la guía

Cuando tengas los PNG, comprueba que existen y que no están vacíos:

```bash
ls -lh ~/FPGA/docs/img/capturas/
file ~/FPGA/docs/img/capturas/*.png
```

En `docs/guia_completa.md`, las marcas pendientes de esta tanda están en las
líneas 719–726. Sustituye cada `[PENDIENTE-ESTUDIANTE: ...]` por su imagen:

```markdown
![Address Editor con las tres direcciones base](img/capturas/address_editor.png)
![Diagrama de bloques completo](img/capturas/block_design_completo.png)
![DMA de recepción: solo MM2S](img/capturas/dma_recepcion_mm2s.png)
![DMA de transmisión: solo S2MM](img/capturas/dma_transmision_s2mm.png)
![FIFO AXI4-Stream 0](img/capturas/fifo_0.png)
![FIFO AXI4-Stream 1](img/capturas/fifo_1.png)
![AXI4-Stream Broadcaster con 2 salidas](img/capturas/axis_broadcaster.png)
![Jerarquía DataStreamDMA expandida](img/capturas/jerarquia_datastreamdma.png)
![Validate Design sin errores](img/capturas/validate_design.png)
```

## 10. Checklist rápido

| # | Captura | Ventana | Nombre sugerido |
|---|---|---|---|
| 1 | Address Editor (3 bases) | Vivado completa | `address_editor.png` |
| 2 | Diagrama completo | Vivado completa | `block_design_completo.png` |
| 3 | DMA recepción (MM2S) | Diálogo | `dma_recepcion_mm2s.png` |
| 4 | DMA transmisión (S2MM) | Diálogo | `dma_transmision_s2mm.png` |
| 5 | FIFO 0 y FIFO 1 | Diálogos | `fifo_0.png`, `fifo_1.png` |
| 6 | Broadcaster (2 MI) | Diálogo | `axis_broadcaster.png` |
| 7 | Jerarquía DataStreamDMA | Vivado completa | `jerarquia_datastreamdma.png` |
| 8 | Validate Design OK | Diálogo | `validate_design.png` |

Ninguna de estas capturas requiere la placa conectada: son evidencia de
Vivado. Las pruebas en placa (UART, LEDs, DMA 16/16, Linux) siguen marcadas
como **REQUIERE HARDWARE**.
