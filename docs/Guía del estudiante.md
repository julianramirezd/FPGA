# Laboratorio: de RTL a Linux embebido en la PYNQ-Z1

**Autores**: Fabian Andres Castaño Usuga, Jorge Hernán López Botero

**Curso**: Instrumentación Científica, Módulo de FPGAs y SoC.

**Guía del estudiante:** Vivado, Vitis y PetaLinux 2022.2

> **Edición para Digilent Arty Z7-20.** El proyecto original se escribió para
> PYNQ-Z1/PYNQ-Z2. La Arty Z7-20 usa el mismo SoC (`xc7z020clg400-1`), la misma
> DDR3 y los mismos pines, así que el RTL, el Block Design y las aplicaciones no
> cambian. Esta edición actualiza el target de placa, el nombre del XDC, el
> flujo de PetaLinux (XSA en lugar de BSP) y las referencias de hardware. Detalle
> de la migración y estado de verificación:
> [`MIGRACION_ARTY_Z7_20.md`](MIGRACION_ARTY_Z7_20.md).

## Sobre esta guía

Esta guía se construyó con ayuda de Claude, un asistente de IA, a partir de un proyecto que nosotros implementamos y validamos. Su propósito es que ustedes desarrollen ese proyecto completo y nos ayuden a convertir la guía en un documento que otros estudiantes puedan replicar en el futuro.

Para eso, les pedimos que agreguen fragmentos de código, fotos de la implementación y capturas de pantalla de las configuraciones y de la creación de los proyectos. Los lugares donde se esperan están marcados como `[Captura: ...]`.

Algunos archivos que les entregaremos contienen **errores introducidos a propósito**, marcados con `<???>`. Quedarán documentados en la guía y ustedes deberán corregirlos, así Jorge y Fabian podrán ver cuánto han aprendido en el curso. Los errores intencionales están solo en los archivos de código y en el archivo de restricciones `pynq_c.xdc`; los comandos y las tablas de la guía están completos.

La guía también puede tener errores involuntarios, porque parte de ella no se probó en hardware. Si algo no funciona como se describe, anótenlo y repórtenlo: eso también mejora el documento.

Esperamos que disfruten el desafío.

## 1. Qué vas a construir

Vas a diseñar un sistema en la FPGA de la Arty Z7-20 y a controlarlo desde el procesador ARM de tres maneras distintas: sin sistema operativo, con FreeRTOS y con Linux embebido. El **hardware es el mismo en las tres**; lo que cambia es el modelo de software.

| Sesión | Tema                                                | Resultado esperado                             |
| ------- | --------------------------------------------------- | ---------------------------------------------- |
| 1       | Hardware: RTL, IP AXI-Lite, AXI-Stream con DMA      | Archivo `hardware_wrapper.xsa` con bitstream |
| 2       | Software: bare-metal y FreeRTOS en Vitis            | Menú por UART y prueba DMA 16/16              |
| 3       | Linux: imagen PetaLinux, overlay y aplicación en C | La misma prueba DMA corriendo bajo Linux       |

### Arquitectura final

```
PS (ARM)  --AXI-Lite-->  RegisterControl_leds  --mode,val-->  fsm_controller --> 4 LEDs
   |                                                              ^
   +--AXI-Lite--> DMA MM2S --> FIFO0 --> broadcaster --+--> FIFO1 -+  (s_axis)
   |                                                    |
   +--AXI-Lite--> DMA S2MM <-- stream_transform <-------+

tick_generator --tick--> fsm_controller
```

### Mapa de direcciones

| Bloque                          | Dirección base | Tamaño |
| ------------------------------- | --------------- | ------- |
| `RegisterControl_leds`        | `0x43C00000`  | 64 KB   |
| DMA de recepción (solo MM2S)   | `0x40400000`  | 64 KB   |
| DMA de transmisión (solo S2MM) | `0x40410000`  | 64 KB   |

Registros del IP de control: **offset `0x00` = MODE** y **offset `0x04` = VALUE**.

| MODE | Estado de la FSM | Comportamiento de los LEDs                                   |
| ---- | ---------------- | ------------------------------------------------------------ |
| 0    | IDLE             | Un LED encendido                                             |
| 1    | RIGHT            | Corrimiento hacia la derecha                                 |
| 2    | LEFT             | Corrimiento hacia la izquierda                               |
| 3    | VALUE            | Muestra los 4 bits de VALUE                                  |
| 4    | DMA              | Muestra los 4 bits bajos de cada dato recibido por el stream |

El `stream_transform` aplica: **si el dato es impar, suma 5; si es par, resta 2** (aritmética de 32 bits sin signo).

### Archivos de apoyo

Tu docente te entrega estos archivos, organizados por carpeta. Los archivos de código traen huecos marcados con `<???>` que debes completar para que compilen y funcionen.

| Carpeta            | Archivos                                                                                 | Se usan en                      |
| ------------------ | ---------------------------------------------------------------------------------------- | ------------------------------- |
| `VivadoFiles`    | `tick_generator.vhd`, `fsm_controller.vhd`, `stream_transform.vhd`, `pynq_c.xdc` | Sesión 1, etapas 1 y 3         |
| `VitisFiles`     | `main_baremetal.c`                                                                     | Sesión 2, bare-metal           |
| `VitisFiles`     | `main_freertos.c`                                                                      | Sesión 2, FreeRTOS             |
| `PetalinuxFiles` | `pynq_z1.bsp`                                                                          | Sesión 3, crear la imagen      |
| `PetalinuxFiles` | `bit2bin.py`                                                                           | Sesión 3, overlay              |
| `PetalinuxFiles` | `fpga_ctl.h`, `fpga_ctl.c`, `main.c`                                               | Sesión 3, aplicación en Linux |

No se entregan `top_leds.vhd` ni los archivos del IP `RegisterControl_leds`: los construyes siguiendo la guía.

---

## 2. Sesión 1: Hardware

### 2.1 Crear el proyecto

1. Abre Vivado 2024.2 y crea un proyecto RTL llamado `lab_fsm`.
2. Selecciona la board PYNQ-Z1.
3. Añade las fuentes VHDL de la etapa 1.

![creacion del proyecto](img/B1.png)

### 2.2 Etapa 1: RTL puro con LEDs y pulsadores

Objetivo: entender la FSM sin procesador. Los switches eligen el modo y los pulsadores fijan el valor.

La FSM avanza solo con el **flanco de subida de `tick`**. El `tick_generator` cuenta ciclos de reloj y cambia el nivel de `tick` cada `HALF_PERIOD_MS` milisegundos. El número de ciclos es `(CLK_FREQ_HZ / 1000) * HALF_PERIOD_MS`, así que el parámetro `CLK_FREQ_HZ` **debe coincidir con el reloj real**. En esta etapa el reloj es el `sysclk` de la placa, de 125 MHz.

Crea `top_leds.vhd`:

```vhdl
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
entity top_leds is
Port (
sysclk : in std_logic;
sw
: in std_logic_vector(1 downto 0);
btn
: in std_logic_vector(3 downto 0);
led
: out std_logic_vector(3 downto 0);
tick
: out std_logic
);
end top_leds;
architecture Behavioral of top_leds is
signal tick_s : std_logic;
signal mode_s : std_logic_vector(2 downto 0);
begin
mode_s <= '0' & sw;
-- 00 IDLE, 01 RIGHT, 10 LEFT, 11 VALUE
u_tick : entity work.tick_generator
generic map (CLK_FREQ_HZ => 125_000_000, HALF_PERIOD_MS =>
125)
port map (clk => sysclk, rst => '1', tick => tick_s);
u_fsm : entity work.fsm_controller
port map (
clk => sysclk, rst => '1',
mode => mode_s, tick => tick_s, val => btn,
leds => led,

s_axis_tdata => (others => '0'),
s_axis_tkeep => (others => '0'),
s_axis_tvalid => '0',
s_axis_tready => open,
s_axis_tlast => '0'
);
tick <= tick_s;
end Behavioral;
```

**Antes de sintetizar**, comprueba la sintaxis de los VHDL: en la consola Tcl de Vivado ejecuta `check_syntax`. Señala los huecos `<???>` en segundos, mientras que la síntesis tarda minutos. *Este comando no se probó al preparar la guía: si en tu versión de Vivado es distinto, corrígelo aquí.*

Añade `arty_z7_20_c.xdc` como restricciones, define `top_leds` como módulo superior y genera el bitstream.

**Prueba en la placa** (Hardware Manager → Program Device):

- `sw = 00`: un LED fijo.
- `sw = 01` o `10`: el LED corre en un sentido u otro, cuatro pasos por segundo.
- `sw = 11`: los LEDs copian los pulsadores en cada flanco de `tick`.

![leds](img/a2.png)

**tick_generator.vhd**
```vhdl
----------------------------------------------------------------------------------
-- RTL Create by Fabian Castano
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tick_generator is
    generic (
        CLK_FREQ_HZ : positive := 125_000_000;
        HALF_PERIOD_MS : positive := 125
            );
    Port (
        clk    : in  std_logic;
        rst    : in  std_logic;
        tick   : out std_logic
         );
end tick_generator;

architecture Behavioral of tick_generator is
    constant COUNT_MAX : positive := 
        (CLK_FREQ_HZ / 1000) * HALF_PERIOD_MS;
    signal count    : natural range 0 to COUNT_MAX -1 := 0;
    signal tick_reg : std_logic := '0';
begin

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '0' then
                count    <= 0;
                tick_reg <= '0';

            elsif count = COUNT_MAX - 1 then
                count    <= 0;
                tick_reg <= not tick_reg;

            else
                count <= count + 1;
            end if;
        end if;
    end process;
    
    tick <= tick_reg;
    
end Behavioral;
```

**fsm_controller.vhd**
```vhdl
------------------------------------------------------------------------
-- IP RTL create by Fabian Castano
------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Entity creation
entity fsm_controller is
    Port (
        clk  : in  std_logic;
        rst  : in  std_logic;
        
        mode : in  std_logic_vector(2 downto 0);
        tick : in  std_logic;
        val  : in  std_logic_vector(3 downto 0);
        
        leds : out std_logic_vector(3 downto 0);

        -- AXI4-Stream slave input
        s_axis_tdata  : in  std_logic_vector(31 downto 0);
        s_axis_tkeep  : in  std_logic_vector(3 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic
    );
end fsm_controller;

architecture Behavioral of fsm_controller is

    type state_type is (IDLE, RIGHT, LEFT, VALUE, DMA);

    signal state    : state_type := IDLE;
    signal tick_prev : std_logic := '0';

    signal led_reg : std_logic_vector(3 downto 0) := "0000";

begin

    s_axis_tready <= '1' when mode = "100" and tick = '1' and tick_prev = '0' else '0';
    leds <= led_reg;

    process(clk)
    begin
        if rising_edge (clk) then

            if rst = '0' then
                state     <= IDLE;
                tick_prev <= '0';
                led_reg   <= "0000";
                
            else
                -- Default: update the selected operating mode
                case mode is
                    when "000"   => state <= IDLE;
                    when "001"   => state <= RIGHT; 
                    when "010"   => state <= LEFT;
                    when "011"   => state <= VALUE;
                    when "100"   => state <= DMA;
                    when others  => state <= IDLE;
                end case;

                -- Remember the previous tick level
                tick_prev <= tick;

                -- Detect only the rising edge of tick
                if tick = '1' and tick_prev = '0' then

                    case state is
                        when IDLE =>
                            led_reg <= "0001";

                        when RIGHT =>
                            if led_reg = "1000" then
                                led_reg <= "0001";
                            else
                                led_reg <= led_reg(2 downto 0) & '0';
                            end if;

                        when LEFT =>
                            if led_reg = "0001" then
                                led_reg <= "1000";
                            else
                                led_reg <= '0' & led_reg(3 downto 1);
                            end if;
                            
                        when VALUE =>
                            led_reg <= val;
                        
                        when DMA =>
                            if s_axis_tvalid = '1' and tick = '1' and tick_prev = '0' then
                                led_reg <= s_axis_tdata(3 downto 0);
                            end if;
                    end case;

                end if;
            end if;
        end if;
    end process;

end Behavioral;
```
![sin errores](img/check1.png)

**Preguntas**

1. ¿Con qué frecuencia ocurre el flanco de subida de `tick`? ¿Por qué no es cada 125 ms?
   `tick_generator` (`vivado/src/tick_generator.vhd:22-45`) cuenta `(CLK_FREQ_HZ/1000)*HALF_PERIOD_MS` ciclos y **alterna** `tick` una vez por periodo (`tick_reg <= not tick_reg`, líneas 35-38) y al llegar al máximo (`count = COUNT_MAX - 1`). Con 125 MHz y 125 ms de semiperiodo:
   `COUNT_MAX = (125_000_000/1000)*125 = 15_625_000` ciclos = 125 ms por semiperiodo.
   `tick` tarda 2×125 ms en volver al nivel activo → **flanco ascendente cada 250 ms = 4 Hz**. El 125 ms es el tiempo de *cada nivel* de `tick`, no el periodo del flanco ascendente; por eso la FSM avanza 4 pasos por segundo. La FSM además detecta solo el flanco ascendente con `tick_prev` (`fsm_controller.vhd:35, 65, 68`).

2. ¿Qué pasaría si dejas `CLK_FREQ_HZ = 125_000_000` pero el reloj real fuera de 100 MHz?
   `COUNT_MAX` se calcula con el parámetro, no con el reloj real (`tick_generator.vhd:11, 22-24`). Con el reloj real a 100 MHz, los 15_625_000 ciclos de `COUNT_MAX` equivalen a 156.25 ms, así que el semiperiodo crece y el flanco ascendente ocurre cada **312.5 ms (3.2 Hz)**: todo va más lento de lo previsto (LEDs y muestreo de DMA al 80 % de la frecuencia esperada) y no se dispara ningún error de síntesis/simulación porque la relación es solo por parámetro. Si el BD hace que el BRAM/FCLK sea de 100 MHz, el genérico debe fijarse a `100_000_000`.

3. El modo `"100"` (DMA) existe en la FSM pero no lo puedes activar con dos switches. ¿Por qué?
   En `top_leds.vhd:23` la selección es `mode_s <= '0' & sw`, es decir `mode` solo puede ser `000` (IDLE), `001` (RIGHT), `010` (LEFT) u `011` (VALUE). El valor `100` (DMA) requiere el tercer bit en alto, imposible con `sw[1:0]`. El modo DMA es alcanzable solo cuando `mode` lo escribe la IP AXI-Lite (`RegisterControl_leds`, `slv_reg0[2:0]`, ver guía §2.3/§3) y lo fija el software escribiendo `4` en MODE (`fpga_ctl.c:fsm_set_mode(FSM_FIFO)` / `main.c:36`; modo FIFO=4 en `fpga_ctl.h`).

### 2.3 Etapa 2: la FSM como IP AXI-Lite

Objetivo: que el procesador, y ya no los switches, escriba MODE y VALUE.

1. **Tools → Create and Package New IP → Create a new AXI4 peripheral.**
2. Nombre: `RegisterControl_leds`. Deja el *vendor*, la librería y la versión por defecto (`xilinx.com`, `user`, `1.0`): así el IP queda identificado como `xilinx.com:user:RegisterControl_leds:1.0`, igual que en el diseño de referencia. Interfaz: **Lite**, esclavo, 32 bits, 4 registros.
3. Selecciona **Edit IP** y modifica los dos VHDL que generó Vivado, como se detalla debajo de esta lista.
4. En el IP Packager, pestaña **Review and Package**, pulsa **Re-Package IP**.
5. En el proyecto principal: **Settings → IP → Repository** y añade la carpeta donde se empaquetó el IP.

**Detalle del paso 3.** Añade los puertos `mode[2:0]` y `val[3:0]` y aliméntalos con los registros 0 y 1:

- En `RegisterControl_leds_v1_0_S00_AXI.vhd`: los dos puertos en la `entity`, las señales `mode_reg` y `val_reg`, y las asignaciones en la zona de lógica de usuario.
- En `RegisterControl_leds_v1_0.vhd`: los dos puertos en la `entity`, en la declaración del componente `S00_AXI` y en su instancia (`mode => mode`, `val => val`).

```vhdl
-- Puertos (entity de ambos archivos)
mode : out std_logic_vector(2 downto 0);
val : out std_logic_vector(3 downto 0);
-- Señales (arquitectura de S00_AXI)
signal mode_reg : std_logic_vector(2 downto 0) := "000";
signal val_reg : std_logic_vector(3 downto 0) := "0000";
-- Lógica de usuario (S00_AXI)
-- Add user logic here
mode_reg <= slv_reg0(2 downto 0);
val_reg <= slv_reg1(3 downto 0);
mode <= mode_reg;
val <= val_reg;
-- User logic ends
```

![](img/b2.png)

![](img/b3.png)

![](img/b4.png)

**Idea clave:** un IP AXI-Lite es una FSM de bus más un banco de registros. Tu lógica solo ve las señales `mode` y `val`.

### 2.4 Etapa 3: AXI-Stream, FIFO y DMA

Objetivo: mover datos entre la memoria y la FPGA sin que el procesador los copie.

Construyes el diseño de bloques a mano. Las tablas de más abajo dicen exactamente cómo debe quedar cada bloque, cómo se conectan y qué direcciones deben tener: si tu diseño no coincide con ellas, ahí está el error.

1. Crea un proyecto nuevo con la placa **Arty z7_20** (parte `xc7z020clg400-1`). Añade `fsm_controller.vhd`, `tick_generator.vhd` y `stream_transform.vhd` como fuentes, y el repositorio del IP `RegisterControl_leds`.
2. Crea un diseño de bloques llamado `hardware`. Añade el **ZYNQ7 Processing System** y ejecuta **Run Block Automation** para aplicar el preset de la placa.
3. En el PS habilita **M\_AXI\_GP0** y **S\_AXI\_GP0**, y comprueba que `FCLK_CLK0` esté a 100 MHz.
4. Añade el resto de bloques y configúralos según la **tabla de parámetros**. `tick_generator`, `fsm_controller` y `stream_transform` se añaden con **Add Module**.
5. Haz las conexiones de la **tabla de conexiones**. Para los enlaces AXI puedes usar **Run Connection Automation**, pero revisa después que coincidan con la tabla.
6. Marca como puertos externos `led` (4 bits) y `tick`, y renómbralos así para que coincidan con `pynq_c.xdc`. Ese archivo incluye líneas de otros puertos (`sysclk`, `sw`, `btn`) que no existen en este diseño: coméntalas.
7. Abre el **Address Editor** y compáralo con la **tabla de direcciones**. Si Vivado asignó otras, corrígelas.
8. **Validate Design** (F6) debe terminar sin errores.
9. Crea el HDL wrapper (**Let Vivado manage wrapper**): se genera `hardware_wrapper`.
10. **Generate Bitstream**.
11. **File → Export → Export Hardware**, marcando **Include bitstream**. Obtienes `hardware_wrapper.xsa`.
12. Opcional: selecciona los dos DMA, los dos FIFO, el broadcaster, `stream_transform_0` y el interconnect de memoria, y agrúpalos con **Create Hierarchy** con el nombre `DataStreamDMA`. Solo ordena el diagrama; no cambia el funcionamiento.

**Tabla de parámetros**

| Bloque                                      | Parámetro                           | Valor                                               |
| ------------------------------------------- | ------------------------------------ | --------------------------------------------------- |
| `axi_dma_reception` (AXI DMA)             | Enable Scatter Gather Engine         | Desactivado                                         |
| `axi_dma_reception` (AXI DMA)             | Enable Write Channel (S2MM)          | Desactivado: solo el canal de lectura MM2S          |
| `axi_dma_reception` (AXI DMA)             | Width of Buffer Length Register      | 8 (opcional; limita cada transferencia a 255 bytes) |
| `axi_dma_transmission` (AXI DMA)          | Enable Scatter Gather Engine         | Desactivado                                         |
| `axi_dma_transmission` (AXI DMA)          | Enable Read Channel (MM2S)           | Desactivado: solo el canal de escritura S2MM        |
| `axi_dma_transmission` (AXI DMA)          | Width of Buffer Length Register      | 8 (opcional; limita cada transferencia a 255 bytes) |
| `fifo_generator_0` y `fifo_generator_1` | Interface Type                       | AXI Stream                                          |
| `fifo_generator_0` y `fifo_generator_1` | Clocking                             | Common clock                                        |
| `fifo_generator_0` y `fifo_generator_1` | TDATA                                | 4 bytes                                             |
| `fifo_generator_0` y `fifo_generator_1` | TLAST                                | Activado                                            |
| `fifo_generator_0` y `fifo_generator_1` | TKEEP                                | Activado                                            |
| `fifo_generator_0` y `fifo_generator_1` | TUSER                                | Ancho 0                                             |
| `fifo_generator_0` y `fifo_generator_1` | Profundidad                          | 16                                                  |
| `axis_broadcaster_0`                      | Todos                                | Valores por defecto                                 |
| `axi_mem_intercon` (AXI Interconnect)     | Slave Interfaces / Master Interfaces | 2 / 1                                               |
| `ps7_0_axi_periph` (AXI Interconnect)     | Slave Interfaces / Master Interfaces | 1 / 3                                               |
| `rst_ps7_0_100M` (Processor System Reset) | Todos                                | Valores por defecto                                 |
| `tick_generator_0`                        | `CLK_FREQ_HZ`                      | 100000000                                           |

**Tabla de conexiones**

| Origen                                 | Destino                                                                                         |
| -------------------------------------- | ----------------------------------------------------------------------------------------------- |
| `processing_system7_0/M_AXI_GP0`     | `ps7_0_axi_periph/S00_AXI`                                                                    |
| `ps7_0_axi_periph/M00_AXI`           | `RegisterControl_leds_0/S00_AXI`                                                              |
| `ps7_0_axi_periph/M01_AXI`           | `axi_dma_reception/S_AXI_LITE`                                                                |
| `ps7_0_axi_periph/M02_AXI`           | `axi_dma_transmission/S_AXI_LITE`                                                             |
| `axi_dma_reception/M_AXI_MM2S`       | `axi_mem_intercon/S00_AXI`                                                                    |
| `axi_dma_transmission/M_AXI_S2MM`    | `axi_mem_intercon/S01_AXI`                                                                    |
| `axi_mem_intercon/M00_AXI`           | `processing_system7_0/S_AXI_GP0`                                                              |
| `axi_dma_reception/M_AXIS_MM2S`      | `fifo_generator_0/S_AXIS`                                                                     |
| `fifo_generator_0/M_AXIS`            | `axis_broadcaster_0/S_AXIS`                                                                   |
| `axis_broadcaster_0/M00_AXIS`        | `stream_transform_0/s_axis`                                                                   |
| `axis_broadcaster_0/M01_AXIS`        | `fifo_generator_1/S_AXIS`                                                                     |
| `stream_transform_0/m_axis`          | `axi_dma_transmission/S_AXIS_S2MM`                                                            |
| `fifo_generator_1/M_AXIS`            | `fsm_controller_0/s_axis`                                                                     |
| `RegisterControl_leds_0/mode`        | `fsm_controller_0/mode`                                                                       |
| `RegisterControl_leds_0/val`         | `fsm_controller_0/val`                                                                        |
| `tick_generator_0/tick`              | `fsm_controller_0/tick` y puerto externo `tick`                                             |
| `fsm_controller_0/leds`              | puerto externo `led`                                                                          |
| `processing_system7_0/FCLK_CLK0`     | Entrada de reloj de todos los demás bloques, incluidos `M_AXI_GP0_ACLK` y `S_AXI_GP0_ACLK` |
| `processing_system7_0/FCLK_RESET0_N` | `rst_ps7_0_100M/ext_reset_in`                                                                 |
| `rst_ps7_0_100M/peripheral_aresetn`  | Entrada de reset de todos los bloques, incluido `fsm_controller_0/rst`                        |

**Tabla de direcciones**

| Segmento                             | Dirección base | Rango                   |
| ------------------------------------ | --------------- | ----------------------- |
| `RegisterControl_leds_0`           | `0x43C00000`  | 64 KB                   |
| `axi_dma_reception` (registros)    | `0x40400000`  | 64 KB                   |
| `axi_dma_transmission` (registros) | `0x40410000`  | 64 KB                   |
| DDR vista por cada DMA               | `0x00000000`  | 512 MB (`0x20000000`) |

El código en C usa estas tres direcciones base como constantes: si Vivado asigna otras, el programa no encontrará los registros.

![](img/b5.png)

![](img/b6.png)

![](img/b7.png)

![](img/b8.png)

![](img/b9a.png)
![](img/b9b.png)

![](img/b10.png)

![](img/b12.png)

![](img/b11.png)

**Qué contiene el diseño**

| Bloque                   | Función                                                    |
| ------------------------ | ----------------------------------------------------------- |
| `processing_system7_0` | ARM, DDR, UART0, SD, Ethernet, USB. `FCLK0 = 100 MHz`     |
| `axi_dma_reception`    | Lee de la DDR (MM2S) y entrega un stream                    |
| `fifo_generator_0`     | Almacena el stream de entrada (16 palabras)                 |
| `axis_broadcaster_0`   | Duplica el stream hacia dos destinos                        |
| `stream_transform_0`   | Calcula x+5 (impar) o x−2 (par)                            |
| `axi_dma_transmission` | Recibe el stream transformado y lo escribe en la DDR (S2MM) |
| `fifo_generator_1`     | Almacena la copia que va a la FSM                           |
| `fsm_controller_0`     | Muestra los datos en los LEDs cuando MODE = 4               |
| `tick_generator_0`     | `CLK_FREQ_HZ = 100 MHz` (coincide con FCLK0)              |

Los dos DMA acceden a la DDR por el puerto **S\_AXI\_GP0** del PS.

**Preguntas**

1. ¿Por qué en esta etapa `CLK_FREQ_HZ` pasó de 125 MHz a 100 MHz?
   El reloj del PL ya no viene del oscilador de la placa (125 MHz, usado en Etapa 1 por `top_leds.vhd:27`), sino de la salida `FCLK_CLK0` del Zynq PS configurada a **100 MHz** en el BD (`vivado/spec/bd_spec.json:108` → `CLK_FREQ_HZ = 100_000_000`, `HALF_PERIOD_MS = 125`; confirmado por `vivado/scripts/verify_bd.py` → "CONFIG.FPGA0_PERIPHERAL_FREQMHZ = 100" y "tick_generator_0 … CLK_FREQ_HZ = 100000000"). La síntesis no corrige el parámetro, así que el genérico del `tick_generator_0` debe escribirse a 100 MHz para que el semiperiodo real sea 125 ms. 

2. La FSM solo consume un dato por flanco de `tick`. ¿Cuánto tarda en mostrarse el dato 16 en los LEDs?
   Un flanco ascendente de `tick` cada 250 ms (ver pregunta 1) y `fsm_controller` carga `s_axis_tdata[3:0]` solo en el flanco ascendente del tick con modo DMA (`fsm_controller.vhd:68, 91-94`; `s_axis_tready` se activa solo en ese flanco, `fsm_controller.vhd:41`). Con datos en ráfaga 16 palabras: **16 × 250 ms = 4.0 s**

3. `fifo_generator_1` tiene profundidad 16. ¿Qué pasaría si se enviaran 32 palabras? Razona sobre el comportamiento del broadcaster.
   La cadena es `MM2S → fifo_0(16) → axis_broadcaster(NUM_MI=2) → {stream_transform → S2MM, fifo_1(16) → FSM/LEDs}`. El broadcaster no puede atender a una salida si la otra no está lista (propaga el `tready` más lento): si la FSM consume a 1 palabra por 250 ms y llegan 32, `fifo_1` se llena tras 16 palabras y des-aserta `tready` hacia el broadcaster; el broadcaster mantiene a `fifo_0` esperando y se propaga el backpressure hasta el canal MM2S del DMA, que deja de pedir datos. **No hay pérdida de datos mientras el backpressure 96 → handshaking sea correcto; la ráfaga completa simplemente tarda más** (hasta vaciarse el FIFO al ritmo de la FSM). Si se desbordara igualmente (p.ej. FIFO mal configurado sin backpressure), se perderían palabras en la salida hacia FSM, no en la rama de `stream_transform` (que comparte el mismo cuello de botella)

---

## 3. Sesión 2: Software en Vitis

### 3.1 Crear la plataforma

1. Abre Vitis 2022.2 y crea una **plataforma** a partir de `hardware_wrapper.xsa`.
2. Añade un dominio **standalone** (bare-metal) sobre `ps7_cortexa9_0`.
3. Compila la plataforma.

![](img/c1.png)

### 3.2 Aplicación bare-metal

Crea una aplicación vacía sobre esa plataforma y reemplaza `main.c` por `main_baremetal.c`. Completa los huecos `<???>` hasta que compile.

La DMA en modo directo funciona siempre igual: **reset → limpiar flags → activar el canal (RUN) → escribir la dirección → escribir la longitud**. Escribir la longitud arranca la transferencia.

```c
// Orden usado: primero S2MM (queda esperando datos), luego MM2S.
Xil_Out32(DMA_S2MM_BASE + S2MM_DA,     RX_BUFFER_ADDR);
Xil_Out32(DMA_S2MM_BASE + S2MM_LENGTH, TRANSFER_BYTES);
Xil_Out32(DMA_MM2S_BASE + MM2S_SA,     TX_BUFFER_ADDR);
Xil_Out32(DMA_MM2S_BASE + MM2S_LENGTH, TRANSFER_BYTES);
```

**Secuencia DMA / main_baremetal.c (corregido)**
```c
#include "xil_printf.h"
#include "xil_io.h"
#include "xil_cache.h"
#include "xparameters.h"
#include "sleep.h"
#include "xuartps.h"
#include <stdint.h>

/* =========================================================
 * AXI DMA
 * ========================================================= */
#define DMA_MM2S_BASE      0x40400000U   // AXI DMA MM2S base address
#define DMA_S2MM_BASE      0x40410000U   // AXI DMA S2MM base address

#define MM2S_DMACR         0x00U         // DMA Control Register
#define MM2S_DMASR         0x04U         // DMA Status Register
#define MM2S_SA            0x18U         // Source Address
#define MM2S_LENGTH        0x28U         // Transfer Length

#define S2MM_DMACR         0x30U         // DMA Control Register
#define S2MM_DMASR         0x34U         // DMA Status Register
#define S2MM_DA            0x48U         // Destination Address
#define S2MM_LENGTH        0x58U         // Transfer Length

#define DMA_CR_RUNSTOP     0x00000001U // Run/Stop bit
#define DMA_CR_RESET       0x00000004U // Reset bit
#define DMA_SR_IOC         0x00001000U // Interrupt on Completion
#define DMA_SR_ERRORS      0x00000770U // Error flags

/* =========================================================
 * FSM AXI-Lite
 * Register 0: MODE
 * Register 1: VALUE
 * ========================================================= */
#define FSM_CONTROL_BASEADDR  0x43C00000U

#define FSM_MODE_REG          0x00U
#define FSM_VALUE_REG         0x04U

#define FSM_MODE_IDLE         0U
#define FSM_MODE_RIGHT        1U
#define FSM_MODE_LEFT         2U
#define FSM_MODE_VALUE        3U
#define FSM_MODE_FIFO         4U

/* =========================================================
 * DMA buffers
 * Each buffer occupies 16 * 4 = 64 bytes.
 * Addresses are aligned to 64 bytes and non-overlapping.
 * Verify that both regions are reserved in DDR.
 * ========================================================= */
#define NUM_WORDS             16U
#define TRANSFER_BYTES        (NUM_WORDS * sizeof(uint32_t))

static volatile uint32_t tx_buffer[NUM_WORDS] __attribute__((aligned(32)));
static volatile uint32_t rx_buffer[NUM_WORDS] __attribute__((aligned(32)));

/* =========================================================
 * FSM control
 * ========================================================= */
static void fsm_set_mode(uint32_t mode) {
	Xil_Out32(FSM_CONTROL_BASEADDR + FSM_MODE_REG, mode);
	xil_printf("FSM MODE = %u\r\n", (unsigned int) mode);
}

static void fsm_set_value(uint32_t value) {
	Xil_Out32(FSM_CONTROL_BASEADDR + FSM_VALUE_REG, value);

	xil_printf("FSM VALUE = 0x%08x (%u)\r\n", (unsigned int) value,
			(unsigned int) value);
}

/* =========================================================
 * Read a decimal number via UART
 *
 * Accepts CR, LF, or CR+LF as line termination.
 * Checks for uint32_t overflow.
 * ========================================================= */
static uint32_t uart_read_uint(void) {
	uint32_t value = 0U;
	uint32_t digit;
	char c;
	int have_digit = 0;

	while (1) {
		c = inbyte();

		if (c == '\r' || c == '\n') {
			/*
			 * Ignore leftover line breaks from the
			 * previous input (for example, CR+LF).
			 */
			if (!have_digit) {
				continue;
			}

			xil_printf("\r\n");
			return value;
		}

		if (c >= '0' && c <= '9') {
			digit = (uint32_t) (c - '0');

			if (value <= (UINT32_MAX - digit) / 10U) {
				value = value * 10U + digit;
				have_digit = 1;
				xil_printf("%c", c);
			} else {
				xil_printf("\r\nNumber out of range. Please try again.\r\n");
				value = 0U;
				have_digit = 0;

				/* Discard the rest of this line. */
				while (1) {
					c = inbyte();
					if (c == '\r' || c == '\n') {
						break;
					}
				}

				xil_printf("Enter the value again: ");
			}
		}
	}
}

/* =========================================================
 * Capture the 16 input data words
 * ========================================================= */
static void read_dma_input(void) {
	xil_printf("\r\n====================================\r\n");
	xil_printf(" DMA INPUT DATA\r\n");
	xil_printf(" Enter 16 decimal integers.\r\n");
	xil_printf("====================================\r\n");

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		xil_printf("Data [%u/%u]: ", (unsigned int) (i + 1U),
				(unsigned int) NUM_WORDS);

		tx_buffer[i] = uart_read_uint();
	}

	xil_printf("\r\nInput data:\r\n");

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		xil_printf("[%u] = %u\r\n", (unsigned int) i,
				(unsigned int) tx_buffer[i]);
	}
}

/* =========================================================
 * Reset DMA
 * ========================================================= */
static void dma_reset(void) {
	Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RESET);
	Xil_Out32(DMA_S2MM_BASE + S2MM_DMACR, DMA_CR_RESET);

	while (Xil_In32(DMA_MM2S_BASE + MM2S_DMACR) & DMA_CR_RESET) {
	}

	while (Xil_In32(DMA_S2MM_BASE + S2MM_DMACR) & DMA_CR_RESET) {
	}
}

/* =========================================================
 * Wait for DMA completion
 * ========================================================= */
static int dma_wait_complete(uint32_t base, uint32_t status_reg) {
	uint32_t status;

	for (uint32_t timeout = 0; timeout < 100000000U; timeout++) {
		status = Xil_In32(base + status_reg);

		if (status & DMA_SR_ERRORS) {
			xil_printf("Error DMA: base=0x%08x, SR=0x%08x\r\n",
					(unsigned int) base, (unsigned int) status);
			return -1;
		}

		if (status & DMA_SR_IOC) {
			return 0;
		}
	}

	xil_printf("Timeout DMA: base=0x%08x, SR=0x%08x\r\n", (unsigned int) base,
			(unsigned int) Xil_In32(base + status_reg));

	return -1;
}

/* =========================================================
 * Calculate the expected result of the PL transform
 *
 * Odd:  x + 5
 * Even: x - 2
 *
 * Arithmetic is uint32_t, just like an unsigned 32-bit
 * operation.
 * ========================================================= */
static uint32_t transform_expected(uint32_t x) {
	if ((x & 1U) != 0U) {
		return x + 5U;
	}

	return x - 2U;
}

/* =========================================================
 * DMA test with 16 data values entered via UART
 * ========================================================= */
static int run_dma_test(void) {
	uint32_t input;
	uint32_t actual;
	uint32_t expected;
	int errors = 0;

	/*
	 * Request the data first.
	 * The buffer is not modified after MM2S starts.
	 */
	read_dma_input();

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		rx_buffer[i] = 0U;
	}

	/*
	 * Prepare memory for the DMA transfers.
	 */
	Xil_DCacheFlushRange((INTPTR) tx_buffer, TRANSFER_BYTES);
	Xil_DCacheFlushRange((INTPTR) rx_buffer, TRANSFER_BYTES);

	xil_printf("\r\nResetting DMA...\r\n");
	dma_reset();

	/* Clear interrupt flags */
	Xil_Out32(DMA_MM2S_BASE + MM2S_DMASR, 0x00007000U);
	Xil_Out32(DMA_S2MM_BASE + S2MM_DMASR, 0x00007000U);

	/* Enable channels */
	Xil_Out32(DMA_S2MM_BASE + S2MM_DMACR, DMA_CR_RUNSTOP);
	Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RUNSTOP);

	/*
	 * Configure S2MM first to receive from the PL.
	 */
	xil_printf("Configuring S2MM: %u bytes...\r\n",
			(unsigned int) TRANSFER_BYTES);

	Xil_Out32(DMA_S2MM_BASE + S2MM_DA, (uint32_t) (INTPTR) rx_buffer);
	Xil_Out32(DMA_S2MM_BASE + S2MM_LENGTH, TRANSFER_BYTES);

	usleep(100);

	/*
	 * Configure MM2S to send the data to the PL.
	 */
	xil_printf("Configuring MM2S: %u bytes...\r\n",
			(unsigned int) TRANSFER_BYTES);

	Xil_Out32(DMA_MM2S_BASE + MM2S_SA, (uint32_t) (INTPTR) tx_buffer);
	Xil_Out32(DMA_MM2S_BASE + MM2S_LENGTH, TRANSFER_BYTES);

	/* Wait for MM2S completion */
	if (dma_wait_complete(DMA_MM2S_BASE, MM2S_DMASR) != 0) {
		xil_printf("MM2S failed.\r\n");
		return -1;
	}

	xil_printf("MM2S completed.\r\n");

	/* Wait for S2MM completion */
	if (dma_wait_complete(DMA_S2MM_BASE, S2MM_DMASR) != 0) {
		xil_printf("S2MM failed.\r\n");
		return -1;
	}

	xil_printf("S2MM completed.\r\n");

	/*
	 * Invalidate the cache to read the data written
	 * by the DMA in DDR.
	 */
	Xil_DCacheInvalidateRange((INTPTR) rx_buffer, TRANSFER_BYTES);

	/*
	 * Compare each result with the transformation
	 * corresponding to the user-entered data.
	 */
	xil_printf("\r\n");
	xil_printf("===============================================\r\n");
	xil_printf(" INDEX | INPUT | RECEIVED | EXPECTED | STATUS\r\n");
	xil_printf("===============================================\r\n");

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		input = tx_buffer[i];
		actual = rx_buffer[i];
		expected = transform_expected(input);

		xil_printf("  %2d   | %7d | %8d | %8d | %s\r\n",
				(unsigned int) (i + 1U), (unsigned int) input,
				(unsigned int) actual, (unsigned int) expected,
				(actual == expected) ? "OK" : "ERROR");

		if (actual != expected) {
			errors++;
		}
	}

	xil_printf("===============================================\r\n");

	if (errors == 0) {
		xil_printf("\r\nDMA TEST PASSED: 16/16 data values correct.\r\n");
		return 0;
	}

	xil_printf("\r\nDMA TEST FAILED: %d of %u data values incorrect.\r\n",
			errors, (unsigned int) NUM_WORDS);

	return -1;
}

/* =========================================================
 * FSM menu
 * ========================================================= */
static void print_menu(void) {
	xil_printf("\r\n========== FSM MENU ==========\r\n");
	xil_printf("0 - Idle\r\n");
	xil_printf("1 - Drift right\r\n");
	xil_printf("2 - Drift left\r\n");
	xil_printf("3 - Show VALUE on the LEDs\r\n");
	xil_printf("4 - Read FIFO and show it on the LEDs + DMA test\r\n");
	xil_printf("==============================\r\n");
	xil_printf("Select mode (0-4): ");
}

/* =========================================================
 * Main program
 * ========================================================= */
int main(void) {
	char command;
	uint32_t value;

	xil_printf("\r\nZynq-7000 | AXI DMA | FSM Control\r\n");

	/* Start in idle mode */
	fsm_set_mode(FSM_MODE_IDLE);

	while (1) {
		print_menu();
		command = inbyte();
		xil_printf("%c\r\n", command);

		switch (command) {
		case '0':
			fsm_set_mode(FSM_MODE_IDLE);
			break;

		case '1':
			fsm_set_mode(FSM_MODE_RIGHT);
			break;

		case '2':
			fsm_set_mode(FSM_MODE_LEFT);
			break;

		case '3':
			value = uart_read_uint();
			fsm_set_value(value);
			fsm_set_mode(FSM_MODE_VALUE);
			break;

		case '4':
			/*
			 * Select FIFO mode before sending the data.
			 */
			fsm_set_mode(FSM_MODE_FIFO);
			usleep(1000);

			if (run_dma_test() != 0) {
				xil_printf("The DMA test failed.\r\n");
			}

			break;

		case '\r':
		case '\n':
			/* Ignore end-of-line */
			break;

		default:
			xil_printf("Invalid command. Use 0, 1, 2, 3, or 4.\r\n");
			break;
		}
	}

	return 0;
}
```

La **caché** es crítica: antes de lanzar la DMA hay que hacer `Xil_DCacheFlushRange` (escribir a la DDR lo que preparó la CPU) y, al terminar, `Xil_DCacheInvalidateRange` (descartar copias viejas para leer lo que escribió la DMA).

**Prueba:** conecta la UART (115200 8N1), ejecuta y usa el menú. La opción 4 pide 16 enteros y debe mostrar 16/16 correctos. Ejemplo: la entrada 0 produce `4294967294`, porque 0 − 2 en 32 bits sin signo hace desbordamiento.

![](img/c2.png)
![](img/cd3.png)


**Preguntas**

1. ¿Qué ocurre si quitas el `Xil_DCacheInvalidateRange`? Pruébalo y explica.
   Antes de lanzar la DMA la CPU vacía sus líneas sucias con `Xil_DCacheFlushRange` (`main_baremetal.c:230-231` → TX y RX a DDR). Al terminar, la DMA escribió `rx_buffer` **en DDR, no en la caché**; sin `InvalidateRange` (`main_baremetal.c:284`) la CPU puede leer valores viejos residentes en caché y la validación "16/16" mostrará datos incorrectos (p.ej. basura o ceros) aunque la DMA haya funcionado. El patrón correcto: flush antes, invalidate después.

2. ¿Por qué se configura primero S2MM y después MM2S?
   El periférico `stream_transform` consume del broadcaster; `S2MM` es el destino de los datos transformados. Si MM2S transmitiera antes de que S2MM esté armado (DA+LENGTH escritos), los datos de la PL llegan a un canal S2MM parado → FIFO lleno/backpressure o error de DMA. El orden en el código es: reset ambos, limpiar flags, `RUN` ambos, `S2MM_DA`, `S2MM_LENGTH` (líneas 250-254), pausa, `MM2S_SA`, `MM2S_LENGTH` (258-262); escribir LENGTH arranca la transferencia. Así S2MM queda esperando y MM2S solo dispara cuando hay dónde aterrizar los datos.

3. `inbyte()` espera con un bucle activo. ¿Qué problema causaría en un sistema con varias tareas?
   `inbyte()` (`main_baremetal.c:86, 115, 351`) bloquea la CPU en un bucle de sondeo: monopoliza el procesador, impide el scheduling de otras tareas y desperdicia potencia. En el diseño FreeRTOS equivalente, `uart_rx` hace sondeo **sin bloqueo** y cede la CPU (`main_freertos.c:107-119`: registra lectura con `XUartPs_IsReceiveData`, `vTaskDelay(1)`) y `cli` espera bloqueada en la cola; un dato perdido se descarta si la cola está llena. Con varias tareas, el sondeo activo de una de ellas degradaría la latencia de todas.

### 3.3 Migración a FreeRTOS

1. En la plataforma, añade un dominio con el SO **freertos10\_xilinx** y recompila.
2. Crea una aplicación sobre ese dominio y reemplaza `main.c` por `main_freertos.c`. Completa los huecos `<???>`.
3. Verifica en la configuración del BSP que el tick sea de 1000 Hz y el heap de al menos 64 KB.

El programa se reparte en tareas:

| Tarea         | Prioridad | Función                                                                    |
| ------------- | --------- | --------------------------------------------------------------------------- |
| `uart_rx`   | 3         | Lee el UART sin bloquear y mete cada byte en una **cola**             |
| `cli`       | 2         | Menú, FSM y DMA. Espera en estado *Blocked* hasta que llega un carácter |
| `heartbeat` | 1         | Incrementa un contador cada 500 ms                                          |

Cambios respecto a bare-metal:

- La espera de entrada ya no es activa: `cli` duerme hasta que la cola tiene datos.
- Los timeouts se miden en *ticks* y se cede la CPU con `vTaskDelay(1)`.
- Los buffers DMA son **arrays estáticos alineados a 32 bytes**, ya no direcciones fijas.
- Se mantiene el flush e invalidate de caché.
- `xil_printf` no es seguro entre hilos: imprime solo una tarea.

**Prueba:** la opción 5 muestra el contador `Heartbeat`. Pulsa la opción 5 varias veces, con pausas, mientras el menú espera: el contador debe seguir subiendo. Eso demuestra que ninguna tarea bloquea el sistema.

![](img/s1.png)
la anterior es una simulacion del resultado ya que no se corrio dicho modo.

**uart_rx_task y dma_wait_complete / main_freertos.c (corregido)**
```c
/* =========================================================
 * Zynq-7000 | AXI DMA | FSM Control - FreeRTOS version
 *
 * Tasks:
 *   uart_rx   (prio 3) reads the UART WITHOUT blocking and stores
 *                      the bytes in a StreamBuffer.
 *   cli       (prio 2) menu + FSM + DMA. Waits for input in
 *                      the Blocked state (does not consume CPU).
 *   heartbeat (prio 1) demonstrates that the scheduler is still
 *                      alive while the user is typing.
 *
 * Note: xil_printf is NOT thread-safe. Here, only the "cli"
 * task prints. If another task needs to print, protect it with
 * a mutex.
 * ========================================================= */
#include <stdint.h>

#include "FreeRTOS.h"
#include "task.h"
#include "queue.h"

#include "xil_printf.h"
#include "xil_io.h"
#include "xil_cache.h"
#include "xparameters.h"
#include "xuartps_hw.h"

/* =========================================================
 * Configuration
 * ========================================================= */
#define RX_STREAM_SIZE        128U
#define INPUT_TIMEOUT_MS      60000U   /* maximum time to type a value */
#define DMA_TIMEOUT_MS        1000U
#define KEY_ESC               0x1B

/* Convert ms to ticks, ensuring at least 1 tick */
static inline TickType_t ms_to_ticks(uint32_t ms) {
	TickType_t t = pdMS_TO_TICKS(ms);
	return (t == 0) ? 1 : t;
}

/* =========================================================
 * AXI DMA
 * ========================================================= */
#define DMA_MM2S_BASE      0x40400000U  // AXI DMA MM2S base address
#define DMA_S2MM_BASE      0x40410000U  // AXI DMA S2MM base address

#define MM2S_DMACR         0x00U        // DMA Control Register
#define MM2S_DMASR         0x04U        // DMA Status Register
#define MM2S_SA            0x18U        // Source Address
#define MM2S_LENGTH        0x28U        // Transfer Length

#define S2MM_DMACR         0x30U        // DMA Control Register
#define S2MM_DMASR         0x34U        // DMA Status Register
#define S2MM_DA            0x48U        // Destination Address
#define S2MM_LENGTH        0x58U        // Transfer Length

#define DMA_CR_RUNSTOP     0x00000001U  // Run/Stop bit
#define DMA_CR_RESET       0x00000004U  // Reset bit
#define DMA_SR_IOC         0x00001000U  // Interrupt on Completion
#define DMA_SR_ERRORS      0x00000770U  // Error flags

/* =========================================================
 * FSM AXI-Lite
 * ========================================================= */
#define FSM_CONTROL_BASEADDR  0x43C00000U
#define FSM_MODE_REG          0x00U
#define FSM_VALUE_REG         0x04U

#define FSM_MODE_IDLE         0U
#define FSM_MODE_RIGHT        1U
#define FSM_MODE_LEFT         2U
#define FSM_MODE_VALUE        3U
#define FSM_MODE_FIFO         4U

/* =========================================================
 * DMA buffers
 * Static arrays in .bss (inside the DDR managed by the linker
 * script), aligned to the A9 cache line (32 B).
 * Fixed addresses are no longer used: they could overwrite code
 * or the heap.
 * ========================================================= */
#define NUM_WORDS             16U
#define TRANSFER_BYTES        (NUM_WORDS * sizeof(uint32_t))

static volatile uint32_t tx_buffer[NUM_WORDS] __attribute__((aligned(32)));
static volatile uint32_t rx_buffer[NUM_WORDS] __attribute__((aligned(32)));

/* =========================================================
 * Shared state
 * ========================================================= */
static QueueHandle_t rx_stream;
static volatile uint32_t current_mode = FSM_MODE_IDLE;
static volatile uint32_t heartbeat_count = 0;

/* =========================================================
 * UART RX task: non-blocking read via registers
 *
 * Low-level macros (xuartps_hw.h) are used instead of
 * XUartPs_CfgInitialize() to avoid reconfiguring the UART that
 * already uses xil_printf as the console.
 *
 * The UART FIFO is 64 bytes; at 115200 baud, about 11.5 bytes/ms
 * are received, so it is polled every tick (1 ms with the default
 * configuration of 1000 Hz).
 * ========================================================= */
static void uart_rx_task(void *arg) {
	(void) arg;

	for (;;) {
		while (XUartPs_IsReceiveData(STDIN_BASEADDRESS)) {
			uint8_t c = (uint8_t) XUartPs_ReadReg(STDIN_BASEADDRESS,
					XUARTPS_FIFO_OFFSET);
			/* If the queue is full, the byte is discarded */
			xQueueSend(rx_stream, &c, 0);
		}
		vTaskDelay(1);
	}
}

/* Returns a byte, or -1 if the timeout expires. The task stays
 * in the Blocked state while waiting. */
static int console_getc(TickType_t timeout) {
	uint8_t c;

	if (xQueueReceive(rx_stream, &c, timeout) == pdTRUE) {
		return (int) c;
	}
	return -1;
}

/* =========================================================
 * FSM control
 * ========================================================= */
static void fsm_set_mode(uint32_t mode) {
	Xil_Out32(FSM_CONTROL_BASEADDR + FSM_MODE_REG, mode);
	current_mode = mode;
	xil_printf("FSM MODE = %u\r\n", (unsigned int) mode);
}

static void fsm_set_value(uint32_t value) {
	Xil_Out32(FSM_CONTROL_BASEADDR + FSM_VALUE_REG, value);
	xil_printf("FSM VALUE = 0x%08x (%u)\r\n", (unsigned int) value,
			(unsigned int) value);
}

/* =========================================================
 * Read a decimal number via UART
 *
 * - Accepts CR, LF, or CR+LF as line termination.
 * - Checks for uint32_t overflow.
 * - Backspace deletes the last digit.
 * - ESC cancels.
 * - If nothing is typed within INPUT_TIMEOUT_MS, it aborts
 *   (the task never stays blocked forever).
 * ========================================================= */
#define INPUT_OK        0
#define INPUT_CANCEL   -1
#define INPUT_TIMEOUT  -2

static int console_read_uint(uint32_t *out) {
	uint32_t value = 0U;
	uint32_t ndigits = 0U;
	int discard = 0;
	int c;

	for (;;) {
		c = console_getc(ms_to_ticks(INPUT_TIMEOUT_MS));

		if (c < 0) {
			xil_printf("\r\nTimeout expired.\r\n");
			return INPUT_TIMEOUT;
		}

		if (c == KEY_ESC) {
			xil_printf("\r\nInput canceled.\r\n");
			return INPUT_CANCEL;
		}

		if (c == '\r' || c == '\n') {
			if (discard) {
				/* End of line with number out of range */
				discard = 0;
				value = 0U;
				ndigits = 0U;
				xil_printf("Enter the value again: ");
				continue;
			}
			if (ndigits == 0U) {
				/* Ignore leftover line breaks (CR+LF) */
				continue;
			}
			xil_printf("\r\n");
			*out = value;
			return INPUT_OK;
		}

		if (discard) {
			continue;
		}

		if ((c == 0x08 || c == 0x7F) && ndigits > 0U) {
			value /= 10U;
			ndigits--;
			xil_printf("\b \b");
			continue;
		}

		if (c >= '0' && c <= '9') {
			uint32_t digit = (uint32_t) (c - '0');

			if (value <= (UINT32_MAX - digit) / 10U) {
				value = value * 10U + digit;
				ndigits++;
				xil_printf("%c", c);
			} else {
				xil_printf("\r\nNumber out of range. Please try again.\r\n");
				discard = 1;
			}
		}
	}
}

/* =========================================================
 * Capture the 16 input data values
 * ========================================================= */
static int read_dma_input(void) {
	int rc;
	uint32_t v;

	xil_printf("\r\n====================================\r\n");
	xil_printf(" DMA INPUT DATA\r\n");
	xil_printf(" Enter 16 decimal integers.\r\n");
	xil_printf(" (ESC cancels)\r\n");
	xil_printf("====================================\r\n");

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		xil_printf("Data [%u/%u]: ", (unsigned int) (i + 1U),
				(unsigned int) NUM_WORDS);

		rc = console_read_uint(&v);
		if (rc != INPUT_OK) {
			return rc;
		}
		tx_buffer[i] = v;
	}

	xil_printf("\r\nInput data:\r\n");
	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		xil_printf("[%u] = %u\r\n", (unsigned int) i,
				(unsigned int) tx_buffer[i]);
	}
	return INPUT_OK;
}

/* =========================================================
 * Reset DMA (with iteration limit)
 * ========================================================= */
static int dma_reset(void) {
	uint32_t guard;

	Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RESET);
	Xil_Out32(DMA_S2MM_BASE + S2MM_DMACR, DMA_CR_RESET);

	for (guard = 1000000U; guard > 0U; guard--) {
		if (!(Xil_In32(DMA_MM2S_BASE + MM2S_DMACR) & DMA_CR_RESET)
				&& !(Xil_In32(DMA_S2MM_BASE + S2MM_DMACR) & DMA_CR_RESET)) {
			return 0;
		}
	}

	xil_printf("DMA reset timeout.\r\n");
	return -1;
}

/* =========================================================
 * Wait for DMA completion
 *
 * It first checks the status immediately (the 64-byte transfer
 * ends in microseconds); if it is not ready, it yields the CPU
 * for 1 tick between reads. The timeout is measured in ticks.
 * ========================================================= */
static int dma_wait_complete(uint32_t base, uint32_t status_reg) {
	const TickType_t start = xTaskGetTickCount();
	const TickType_t limit = ms_to_ticks(DMA_TIMEOUT_MS);
	uint32_t status;

	for (;;) {
		status = Xil_In32(base + status_reg);

		if (status & DMA_SR_ERRORS) {
			xil_printf("Error DMA: base=0x%08x, SR=0x%08x\r\n",
					(unsigned int) base, (unsigned int) status);
			return -1;
		}

		if (status & DMA_SR_IOC) {
			return 0;
		}

		if ((xTaskGetTickCount() - start) >= limit) {
			xil_printf("Timeout DMA: base=0x%08x, SR=0x%08x\r\n",
					(unsigned int) base,
					(unsigned int) Xil_In32(base + status_reg));
			return -1;
		}

		vTaskDelay(1);
	}
}

/* =========================================================
 * Expected result of the PL transformer
 * Odd: x + 5    Even: x - 2   (unsigned uint32_t)
 * ========================================================= */
static uint32_t transform_expected(uint32_t x) {
	if ((x & 1U) != 0U) {
		return x + 5U;
	}
	return x - 2U;
}

/* =========================================================
 * DMA test with 16 data values entered via UART
 * Returns: 0 = OK, -1 = failure, 1 = canceled by user
 * ========================================================= */
static int run_dma_test(void) {
	uint32_t input, actual, expected;
	int errors = 0;

	if (read_dma_input() != INPUT_OK) {
		return 1;
	}

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		rx_buffer[i] = 0U;
	}

	/* Write to DDR what the DMA sees */
	Xil_DCacheFlushRange((INTPTR) tx_buffer, TRANSFER_BYTES);
	Xil_DCacheFlushRange((INTPTR) rx_buffer, TRANSFER_BYTES);

	xil_printf("\r\nResetting DMA...\r\n");
	if (dma_reset() != 0) {
		return -1;
	}

	/* Clear interrupt flags */
	Xil_Out32(DMA_MM2S_BASE + MM2S_DMASR, 0x00007000U);
	Xil_Out32(DMA_S2MM_BASE + S2MM_DMASR, 0x00007000U);

	/* Enable channels */
	Xil_Out32(DMA_S2MM_BASE + S2MM_DMACR, DMA_CR_RUNSTOP);
	Xil_Out32(DMA_MM2S_BASE + MM2S_DMACR, DMA_CR_RUNSTOP);

	/* S2MM first: it is ready to receive from the PL */
	xil_printf("Configuring S2MM: %u bytes...\r\n",
			(unsigned int) TRANSFER_BYTES);
	Xil_Out32(DMA_S2MM_BASE + S2MM_DA, (uint32_t) (INTPTR) rx_buffer);
	Xil_Out32(DMA_S2MM_BASE + S2MM_LENGTH, TRANSFER_BYTES);

	/* Then MM2S: sends the data to the PL */
	xil_printf("Configuring MM2S: %u bytes...\r\n",
			(unsigned int) TRANSFER_BYTES);
	Xil_Out32(DMA_MM2S_BASE + MM2S_SA, (uint32_t) (INTPTR) tx_buffer);
	Xil_Out32(DMA_MM2S_BASE + MM2S_LENGTH, TRANSFER_BYTES);

	if (dma_wait_complete(DMA_MM2S_BASE, MM2S_DMASR) != 0) {
		xil_printf("MM2S failed.\r\n");
		return -1;
	}
	xil_printf("MM2S completed.\r\n");

	if (dma_wait_complete(DMA_S2MM_BASE, S2MM_DMASR) != 0) {
		xil_printf("S2MM failed.\r\n");
		return -1;
	}
	xil_printf("S2MM completed.\r\n");

	/* Read from DDR what the DMA wrote */
	Xil_DCacheInvalidateRange((INTPTR) rx_buffer, TRANSFER_BYTES);

	xil_printf("\r\n");
	xil_printf("===============================================\r\n");
	xil_printf(" INDEX | INPUT | RECEIVED | EXPECTED | STATUS\r\n");
	xil_printf("===============================================\r\n");

	for (uint32_t i = 0; i < NUM_WORDS; i++) {
		input = tx_buffer[i];
		actual = rx_buffer[i];
		expected = transform_expected(input);

		xil_printf("  %2u   | %7u | %8u | %8u | %s\r\n",
				(unsigned int) (i + 1U), (unsigned int) input,
				(unsigned int) actual, (unsigned int) expected,
				(actual == expected) ? "OK" : "ERROR");

		if (actual != expected) {
			errors++;
		}
	}

	xil_printf("===============================================\r\n");

	if (errors == 0) {
		xil_printf("\r\nDMA TEST PASSED: 16/16 data values correct.\r\n");
		return 0;
	}

	xil_printf("\r\nDMA TEST FAILED: %d of %u data values incorrect.\r\n",
			errors, (unsigned int) NUM_WORDS);
	return -1;
}

/* =========================================================
 * FSM menu
 * ========================================================= */
static void print_menu(void) {
	xil_printf("\r\n========== FSM MENU ==========\r\n");
	xil_printf("0 - Idle\r\n");
	xil_printf("1 - Drift right\r\n");
	xil_printf("2 - Drift left\r\n");
	xil_printf("3 - Show VALUE on the LEDs\r\n");
	xil_printf("4 - Read FIFO and show it on the LEDs + DMA test\r\n");
	xil_printf("5 - System status\r\n");
	xil_printf("==============================\r\n");
	xil_printf("Select mode (0-5): ");
}

/* =========================================================
 * CLI task
 * ========================================================= */
static void cli_task(void *arg) {
	uint32_t value;
	int c, rc;

	(void) arg;

	xil_printf("\r\nZynq-7000 | AXI DMA | FSM Control | FreeRTOS\r\n");
	fsm_set_mode(FSM_MODE_IDLE);

	for (;;) {
		print_menu();

		/* Blocked until a character arrives */
		c = console_getc(portMAX_DELAY);
		if (c < 0) {
			continue;
		}
		xil_printf("%c\r\n", c);

		switch (c) {
		case '0':
			fsm_set_mode(FSM_MODE_IDLE);
			break;

		case '1':
			fsm_set_mode(FSM_MODE_RIGHT);
			break;

		case '2':
			fsm_set_mode(FSM_MODE_LEFT);
			break;

		case '3':
			xil_printf("Value: ");
			if (console_read_uint(&value) == INPUT_OK) {
				fsm_set_value(value);
				fsm_set_mode(FSM_MODE_VALUE);
			}
			break;

		case '4':
			/* FIFO mode before sending the data */
			fsm_set_mode(FSM_MODE_FIFO);
			vTaskDelay(ms_to_ticks(1));

			rc = run_dma_test();
			if (rc < 0) {
				xil_printf("The DMA test failed.\r\n");
			}
			break;

		case '5':
			xil_printf("Current FSM mode: %u\r\n", (unsigned int) current_mode);
			xil_printf("Heartbeat       : %u\r\n",
					(unsigned int) heartbeat_count);
			xil_printf("Free heap       : %u bytes\r\n",
					(unsigned int) xPortGetFreeHeapSize());
			break;

		case '\r':
		case '\n':
			/* Ignore end of line */
			break;

		default:
			xil_printf("Invalid command. Use 0 to 5.\r\n");
			break;
		}
	}
}

/* =========================================================
 * Heartbeat task: if the counter keeps increasing while the
 * menu waits for a key, the system is not blocked.
 * ========================================================= */
static void heartbeat_task(void *arg) {
	(void) arg;

	for (;;) {
		heartbeat_count++;
		vTaskDelay(ms_to_ticks(500));
	}
}

/* =========================================================
 * main
 * ========================================================= */
int main(void) {
	rx_stream = xQueueCreate(RX_STREAM_SIZE, sizeof(uint8_t));
	configASSERT(rx_stream != NULL);

	xTaskCreate(uart_rx_task, "uart_rx", configMINIMAL_STACK_SIZE, NULL, 3, NULL);
	xTaskCreate(cli_task, "cli", 2048, NULL, 2, NULL);
	xTaskCreate(heartbeat_task, "heartbeat", configMINIMAL_STACK_SIZE, NULL, 1, NULL);

	vTaskStartScheduler();

	/* Only reached if there is not enough heap memory for the scheduler */
	for (;;) {
	}

	return 0;
}
```

**Preguntas**

1. ¿Por qué `uart_rx` tiene mayor prioridad que `cli`?
   El FIFO del UART es de 64 bytes y a 115200 8N1 llegan ≈ 11.5 bytes/ms; si `cli` (prioritaria más baja, 2) monopolizara la CPU, el FIFO se desbordaría y se perderían caracteres tecleados. `uart_rx` (prioridad 3, `main_freertos.c:524`) drena el FIFO rápido con sondeo no bloqueante; `cli` (2, línea 525) procesa el menú solo cuando hay datos; `heartbeat` (1, línea 526) demuestra que el sistema sigue vivo. Prioridades: `uart_rx (3) > cli (2) > heartbeat (1)` — prioridad de respuesta, no de flujo de datos.

2. El FIFO del UART es de 64 bytes y a 115200 baudios llegan unos 11,5 bytes por milisegundo. ¿Qué pasaría si `uart_rx` sondeara cada 10 ms?
   Entre sondeos entrarían ~115 bytes, más que el FIFO de 64 → los bytes que llegan cuando el FIFO está lleno se pierden (el registro de estado lo indica, pero el código actual descarta si la cola está llena, `main_freertos.c:114-115`). Resultado: líneas truncadas/corrompidas al teclear rápido, respuestas UART incorrectas y riesgo de cuelgue aparente en `cli`. Con sondeo cada 1 ms (igual al tick de 1000 Hz) caben holgadamente los ~11.5 bytes. `[REQUIERE HARDWARE]` Comprobación empírica pendiente.

3. ¿Qué ventaja tendría usar interrupciones en lugar de sondeo?
   El UART dispararía IRQ solo cuando hay un dato recibido: latencia acotada e independiente del periodo de tick, CPU libre para dormir o ejecutar otras tareas (mejor para bajo consumo y sistemas multifunción), y sin riesgo de desbordamiento aunque suba la carga. El sondeo actual es simple y suficiente a 115200 8N1 con tick de 1 ms, pero no escala; interrupciones + ring buffer (o `xQueue` desde ISR) es la práctica estándar. Coste: más complejidad (ISR, `XUartPs` con `XUartPs_SetHandler`, descongestión desde IRQ).

---

## 4. Sesión 3: Linux embebido con PetaLinux

### 4.1 Qué cambia respecto a bare-metal

| Tema                      | Bare-metal / FreeRTOS                  | Linux                                                         |
| ------------------------- | -------------------------------------- | ------------------------------------------------------------- |
| Arranque                  | `ps7_init` y FSBL cargan el programa | FSBL → U-Boot → kernel → *root filesystem*               |
| Descripción del hardware | `xparameters.h` en compilación      | **Device tree** en tiempo de arranque                   |
| Acceso a registros        | Puntero directo                        | Memoria virtual: `mmap` sobre `/dev/mem`                  |
| Caché                    | Tú haces flush e invalidate           | `/dev/mem` abierto con `O_SYNC` es **no cacheable** |
| Memoria para DMA          | Dirección fija en tu programa         | La gestiona el kernel                                         |
| Carga del bitstream       | Dentro de `BOOT.BIN`                 | FPGA Manager + overlay en tiempo de ejecución                |

### 4.2 Crear la imagen desde el XSA

El BSP ya contiene la configuración necesaria (sistema de archivos EXT4, UART, memoria y paquetes). No tienes que configurar el kernel ni el *rootfs*.
La Arty Z7-20 no tiene un BSP compatible con PetaLinux 2022.2 (el de Digilent es
de 2017.4). El hardware se importa desde el **XSA** que exporta Vivado: ese
archivo ya contiene la configuración del PS7 (DDR, UART, SD, QSPI), el bitstream
y el mapa de periféricos. El resto (kernel, rootfs, device tree) lo genera
PetaLinux con la plantilla `zynq`.

```bash
source /opt/petalinux/2022.2/settings.sh
petalinux-create -t project --template zynq -n arty_z7_20
cd arty_z7_20
petalinux-config --get-hw-description=..    #directorio que contiene hardware_wrapper.xsa
petalinux-build
```

La primera compilación completa tarda horas. Tu docente te indicará si debes usar la caché compartida (`sstate-cache`) o la imagen ya compilada.

Empaqueta `BOOT.BIN`:

```bash
petalinux-package --boot --format BIN \
  --fsbl images/linux/zynq_fsbl.elf \
  --fpga images/linux/system.bit \
  --u-boot --force
```

![](img/compilacion_fsm_demo_cross.png)

### 4.3 Preparar la tarjeta SD

Crea dos particiones:

- **Partición 1**, FAT32 (512 MB): copia `BOOT.BIN`, `image.ub` y `boot.scr` desde `images/linux/`.
- **Partición 2**, ext4 (resto): extrae el sistema de archivos.

```bash
sudo tar xf images/linux/rootfs.tar.gz -C /media/$USER/rootfs
sync
```

Pon el jumper de arranque en **SD**, conecta el cable micro-USB y la red, y abre la consola serie a 115200 baudios. Debes ver FSBL, U-Boot, el kernel y finalmente el prompt de login.

![](img/d1.png)

### 4.4 Cargar tu diseño con un overlay

El `system.bit` incluido en la imagen es el del BSP. Tu diseño se carga **en tiempo de ejecución** con un *device tree overlay*, sin recompilar nada.

**Paso 1. Convertir el bitstream.** El FPGA Manager del Zynq exige un archivo `.bin` sin la cabecera de Vivado y con los bytes de cada palabra invertidos. `bit2bin.py` lo hace:

```python
import struct, sys
d = open(sys.argv[1], 'rb').read()
i = 2 + struct.unpack('>H', d[0:2])[0] + 2
for key in b'abcd':
    assert d[i] == key
    i += 3 + struct.unpack('>H', d[i+1:i+3])[0]
assert d[i] == ord('e')
n = struct.unpack('>I', d[i+1:i+5])[0]
raw = d[i+5:i+5+n]
out = b''.join(raw[j:j+4][::-1] for j in range(0, len(raw), 4))
open(sys.argv[2], 'wb').write(out)
```

```bash
python3 bit2bin.py hardware_wrapper.bit mi_diseno.bin
hexdump -C -n 64 mi_diseno.bin
```

![](img/hexdump_mi_diseno.png)

**Comprueba el resultado:** en el volcado deben aparecer los bytes `66 55 99 aa` cerca del inicio y **ningún texto legible**. Si ves el nombre del diseño o la fecha, el archivo todavía tiene la cabecera del `.bit`, y el kernel lo rechazará con el mensaje *Invalid bitstream, could not find a sync word*.

**Paso 2. El overlay.** Crea `mi_diseno.dts` en el PC:

```dts
/dts-v1/;
/plugin/;
/ {
    fragment@0 {
        target-path = "/fpga-full";
        __overlay__ {
            firmware-name = "mi_diseno.bin";
        };
    };
};
```

```bash
dtc -@ -I dts -O dtb -o mi_diseno.dtbo mi_diseno.dts
```

**Paso 3. Cargarlo en la placa.**

```bash
sudo cp mi_diseno.bin mi_diseno.dtbo /lib/firmware/
sudo mkdir /sys/kernel/config/device-tree/overlays/full
echo -n mi_diseno.dtbo | sudo tee /sys/kernel/config/device-tree/overlays/full/path
cat /sys/class/fpga_manager/fpga0/state
```

El estado debe ser `operating`. Si falla, `dmesg | tail` indica la causa; el error `Direct firmware load ... failed with error -2` significa que el nombre del archivo en `/lib/firmware` no coincide con `firmware-name`.

![](img/fpga_manager_state_SIMULADO.png)
imagen simulada de como se veria el resultado

Para descargarlo: `sudo rmdir /sys/kernel/config/device-tree/overlays/full`.

**Paso 4. Verificar que responde.**

```bash
sudo devmem 0x43C00000          # lee MODE
sudo devmem 0x43C00000 32 1     # RIGHT: los LEDs corren
sudo devmem 0x43C00000 32 0     # vuelve a IDLE
```

Si la lectura responde, la PL y su reloj están activos. Si la consola se queda colgada, el bitstream no se cargó.

![](img/devmem_mode_SIMULADO.png)


### 4.5 La aplicación en C

El código de `fpga_ctl.c` es el mismo que ya conoces, adaptado al modelo de Linux:

```c
fd  = open("/dev/mem", O_RDWR | O_SYNC);     // O_SYNC: mapeo no cacheable
fsm = mmap(NULL, 0x1000, PROT_READ | PROT_WRITE, MAP_SHARED, fd, FSM_BASE);
fsm[0] = 4;                                   // MODE = FIFO
```

**fpga_ctl.c (corregido)**
```c
#define _DEFAULT_SOURCE
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <time.h>
#include <sys/mman.h>
#include "fpga_ctl.h"

/* DMA AXI Registers (direct mode) */
#define MM2S_DMACR 0x00       // DMA Control Register
#define MM2S_DMASR 0x04       // DMA Status Register
#define MM2S_SA    0x18       // Source Address
#define MM2S_LEN   0x28       // Transfer Length
#define S2MM_DMACR 0x30       // DMA Control Register
#define S2MM_DMASR 0x34       // DMA Status Register
#define S2MM_DA    0x48       // Destination Address
#define S2MM_LEN   0x58       // Transfer Length

#define CR_RUN     0x1        // DMA Run/Stop
#define CR_RESET   0x4        // DMA Reset
#define SR_IOC     0x1000     // Interrupt on Complete
#define SR_ERR     0x770      // Error bits (SR[12:6] + SR[3:0])

static int fd = -1;

// vectors definition for dma transfer
static volatile uint32_t *fsm, *dma_tx, *dma_rx;
static volatile uint32_t *txb, *rxb;

// function to map physical address to virtual address for DMA and FSM registers
static volatile uint32_t *map(off_t phys, size_t size)
{
    void *p = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, phys);
    return (p == MAP_FAILED) ? NULL : (volatile uint32_t *)p;
}

// inline functions to read and write to memory-mapped registers
static inline void wr(volatile uint32_t *base, uint32_t off, uint32_t v)
{
    base[off / 4] = v;
}

// inline function to read from memory-mapped registers
static inline uint32_t rd(volatile uint32_t *base, uint32_t off)
{
    return base[off / 4];
}


#ifdef SIMULATED_HARDWARE
#include <stdlib.h>
static uint32_t sim_fsm_mem[1024];
static uint32_t sim_dma_tx_mem[1024];
static uint32_t sim_dma_rx_mem[1024];
static uint32_t sim_txb_mem[1024];
static uint32_t sim_rxb_mem[1024];

int hw_init(void)
{
    fsm    = sim_fsm_mem;
    dma_tx = sim_dma_tx_mem;
    dma_rx = sim_dma_rx_mem;
    txb    = sim_txb_mem;
    rxb    = sim_rxb_mem;
    printf("[SIMULACIÓN] Modo hardware simulado activo (sin /dev/mem ni privilegios root).\n");
    return 0;
}

void hw_close(void)
{
    fsm = dma_tx = dma_rx = txb = rxb = NULL;
}
#else
/* ---------------------------------------------------------
 * Initialization
 * --------------------------------------------------------- */
int hw_init(void)
{
    fd = open("/dev/mem", O_RDWR | O_SYNC);
    if (fd < 0) { perror("open /dev/mem"); return -1; }

    fsm    = map(FSM_BASE, 0x1000);
    dma_tx = map(DMA_MM2S_BASE, 0x1000);
    dma_rx = map(DMA_S2MM_BASE, 0x1000);
    txb    = map(TX_PHYS, 0x1000);
    rxb    = map(RX_PHYS, 0x1000);

    if (!fsm || !dma_tx || !dma_rx || !txb || !rxb) {
        perror("mmap");
        return -1;
    }
    return 0;
}

void hw_close(void)
{
    if (fd >= 0) close(fd);
    fd = -1;
}
#endif

/* ---------------------------------------------------------
 * FSM
 * --------------------------------------------------------- */
void fsm_set_mode(uint32_t mode)   { wr(fsm, 0x00, mode); }
void fsm_set_value(uint32_t value) { wr(fsm, 0x04, value); }

/* ---------------------------------------------------------
 * DMA
 * --------------------------------------------------------- */
uint32_t *dma_tx_buf(void) { return (uint32_t *)txb; }
uint32_t *dma_rx_buf(void) { return (uint32_t *)rxb; }

/* Odd: x + 5, Even: x - 2 */
uint32_t transform_expected(uint32_t x)
{
    return (x & 1U) ? x + 5U : x - 2U;
}

static int dma_wait(volatile uint32_t *base, uint32_t sr_off, const char *name)
{
    struct timespec t0, t;
    clock_gettime(CLOCK_MONOTONIC, &t0);

    for (;;) {
        uint32_t sr = rd(base, sr_off);
        if (sr & SR_ERR) {
            fprintf(stderr, "Error DMA %s: SR=0x%08x\n", name, sr);
            return -1;
        }
        if (sr & SR_IOC) return 0;

        clock_gettime(CLOCK_MONOTONIC, &t);
        if ((t.tv_sec - t0.tv_sec) > 1) {
            fprintf(stderr, "Timeout DMA %s: SR=0x%08x\n", name, sr);
            return -1;
        }
    }
}

int dma_run(void)
{
    const uint32_t bytes = NUM_WORDS * sizeof(uint32_t);

    for (int i = 0; i < NUM_WORDS; i++) rxb[i] = 0;

    /* Reset both channels */
    wr(dma_tx, MM2S_DMACR, CR_RESET);
    wr(dma_rx, S2MM_DMACR, CR_RESET);
    while (rd(dma_tx, MM2S_DMACR) & CR_RESET) ;
    while (rd(dma_rx, S2MM_DMACR) & CR_RESET) ;

    /* Clear flags and enable channels */
    wr(dma_tx, MM2S_DMASR, 0x7000);
    wr(dma_rx, S2MM_DMASR, 0x7000);
    wr(dma_rx, S2MM_DMACR, CR_RUN);
    wr(dma_tx, MM2S_DMACR, CR_RUN);

    /* S2MM first (receives), then MM2S (sends) */
    wr(dma_rx, S2MM_DA,  RX_PHYS);
    wr(dma_rx, S2MM_LEN, bytes);
    usleep(100);
    wr(dma_tx, MM2S_SA,  TX_PHYS);
    wr(dma_tx, MM2S_LEN, bytes);

    if (dma_wait(dma_tx, MM2S_DMASR, "MM2S")) return -1;
    if (dma_wait(dma_rx, S2MM_DMASR, "S2MM")) return -1;
    return 0;
}

// ----------------------------------------------------------
// ----------------------------------------------------------
// ----------------------------------------------------------
// ----------------------------------------------------------
// ----------------------------------------------------------
// ----------------------------------------------------------
// ----------------------------------------------------------
// ----------------------------------------------------------

/* ---------------------------------------------------------
 * Load the Bitstream and Clock 
 * --------------------------------------------------------- */
static int write_sysfs(const char *path, const char *value)
{
    FILE *f = fopen(path, "w");
    if (!f) { perror(path); return -1; }
    fputs(value, f);
    if (fclose(f) != 0) { perror(path); return -1; }
    return 0;
}

int pl_load(const char *bin_path)
{
    const char *name = strrchr(bin_path, '/');
    name = name ? name + 1 : bin_path;

    /* Copy to /lib/firmware */
    char dst[256];
    snprintf(dst, sizeof dst, "/lib/firmware/%s", name);

    FILE *in = fopen(bin_path, "rb");
    if (!in) { perror(bin_path); return -1; }
    FILE *out = fopen(dst, "wb");
    if (!out) { perror(dst); fclose(in); return -1; }

    char buf[4096];
    size_t n;
    while ((n = fread(buf, 1, sizeof buf, in)) > 0)
        fwrite(buf, 1, n, out);
    fclose(in);
    fclose(out);

    /* Program the PL (flags=0: full bitstream) */
    if (write_sysfs("/sys/class/fpga_manager/fpga0/flags", "0")) return -1;
    if (write_sysfs("/sys/class/fpga_manager/fpga0/firmware", name)) return -1;

    /* Check status */
    char state[32] = {0};
    FILE *s = fopen("/sys/class/fpga_manager/fpga0/state", "r");
    if (s) { fgets(state, sizeof state, s); fclose(s); }
    printf("fpga_manager: %s", state);

    return strncmp(state, "operating", 9) == 0 ? 0 : -1;
}

int pl_clock_init(void)
{
    int own = (fd < 0);
    if (own) {
        fd = open("/dev/mem", O_RDWR | O_SYNC);
        if (fd < 0) { perror("open /dev/mem"); return -1; }
    }

    volatile uint32_t *slcr = map(SLCR_BASE, 0x1000);
    if (!slcr) { perror("mmap SLCR"); return -1; }

    wr(slcr, 0x008, 0xDF0D);        /* SLCR_UNLOCK */
    wr(slcr, 0x170, 0x00200500);    /* FCLK0 = 100 MHz (IO PLL 1000/5/2) */
    wr(slcr, 0x900, 0xF);           /* level shifters PS<->PL */
    wr(slcr, 0x240, 0x0);           /* release PL resets */
    wr(slcr, 0x004, 0x767B);        /* SLCR_LOCK */

    munmap((void *)slcr, 0x1000);
    if (own) { close(fd); fd = -1; }
    return 0;
}
```

Compila y ejecuta en la placa, **sin argumentos**, porque el overlay ya cargó la PL:

```bash
gcc -O2 -Wall main.c fpga_ctl.c -o fsm_demo
sudo ./fsm_demo
```

![](img/d1.png)

Prueba las opciones 1, 2 y 3 (LEDs) y luego la 4. Debes obtener otra vez **16/16 datos correctos**.

![](img/cd3.png)

**Imagenes de la placa en funcionamiento**

![](img/fijos.jpeg)
leds fijos

![](img/derecha.jpeg)
leds hacia la derecha

![](img/izquierda.jpeg)
leds hacia la izquierda

![](img/parpadeoled.jpeg)
led 01 parpadeo 

![](img/parpadeo.jpeg)
leds rgb  parpadeo 

![](img/color.jpeg)
cambio de color de leds rgb


**Preguntas**

1. ¿Por qué aquí no hace falta `Xil_DCacheFlushRange`?
   Los accesos a los registros y buffers en `fpga_ctl.c` usan `mmap(... O_SYNC)` sobre `/dev/mem` (`fpga_ctl.c:35, 81`). `O_SYNC` fuerza accesos síncronos no cacheables (strongly-ordered/device memory): no se crean copias cacheadas de las escrituras de la CPU ni se leen líneas viejas, por lo que la coherencia con la DMA queda garantizada sin flush/invalidate explícitos. Es la diferencia de modelo frente a bare-metal (`Xil_DCacheFlushRange/InvalidateRange`, `main_baremetal.c:230-231, 284`) y FreeRTOS (`main_freertos.c:340-341, 381`).
2. Los buffers están en `0x1C000000`. ¿Quién decide que esa zona no la use Linux para otra cosa? (Lee la nota de la sección 5.)
   `/proc/iomem` (con root) muestra `00000000-1fffffff : System RAM`, es decir el kernel considera suya toda el área. La prueba funciona "porque el kernel normalmente no ha usado esas páginas todavía, pero no hay garantía" (guía §5). El mecanismo correcto es un nodo `reserved-memory` con `no-map` en el device tree:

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

3. Resume en una tabla qué cambió entre bare-metal, FreeRTOS y Linux para: acceso a registros, caché, memoria DMA y carga del bitstream.
    Aspecto | Bare-metal (`main_baremetal.c`) | FreeRTOS (`main_freertos.c`) | Linux (`fpga_ctl.c`) |
|---|---|---|---|
| **Acceso a registros** | Direcciones físicas fijas; `Xil_Out32` (`main_baremetal.c:61-71`) | Ídem (`main_freertos.c` mismo patrón) | `mmap` sobre `/dev/mem` + `O_SYNC` a direcciones físicas `0x43C00000`, `0x40400000`, `0x40410000` (`fpga_ctl.c:27-29, 35, 81`) |
| **Caché** | `Xil_DCacheFlushRange` antes de DMA; `InvalidateRange` después (`main_baremetal.c:230-231, 284`) | Ídem (`main_freertos.c:340-341, 381`) | No hace falta: `O_SYNC` (no cacheable) en `mmap` (`fpga_ctl.c:81`) |
| **Memoria DMA** | Buffers estáticos alineados (`main_baremetal.c:55-56`); direcciones fijas en DDR | Buffers `.bss` estáticos alineados a 32 B (`main_freertos.c:86-87`) | Buffers fijos `TX_PHYS=0x1C000000`, `RX_PHYS=0x1C001000`, `mmap` de 4 KB (`fpga_ctl.h`, `fpga_ctl.c:92-96`); reserved-memory recomendado (§5 de la guía, `system-user.dtsi`) |
| **Carga del bitstream** | Fuera de la app: Hardware Manager (Vivado) / FSBL antes del programa | Ídem | En runtime desde Linux: `pl_load()` copia el `.bin` a `/lib/firmware/` y escribe `/sys/class/fpga_manager/fpga0/{flags,firmware}` + configura `FCLK0` vía SLCR (`pl_load`, `pl_clock_init` en `fpga_ctl.c`); overlays con `mi_diseno.dts` (`firmware-name`, target-path `/fpga-full`) |
---

## 5. Nota adicional: memoria de la DMA

En esta práctica los buffers están en `0x1C000000` y `0x1C001000`. En este sistema Linux **no reserva** esa zona: `/proc/iomem` (con `sudo`) muestra `00000000-1fffffff : System RAM`, o sea, el kernel considera suya toda la memoria. La prueba funciona porque el kernel normalmente no ha usado esas páginas todavía, pero no hay garantía.

La solución correcta es un nodo `reserved-memory` en el device tree:

```dts
reserved-memory {
    #address-cells = <1>;
    #size-cells = <1>;
    ranges;
    dma_buf: dma_buf@1c000000 {
        reg = <0x1c000000 0x100000>;
        no-map;
    };
};
```

Ese nodo se añade en `project-spec/meta-user/recipes-bsp/device-tree/files/system-user.dtsi` y obliga a modificar el BSP y reconstruir la imagen. No lo haremos en esta práctica, pero conviene que lo conozcas.

## 6. Problemas frecuentes

| Síntoma                                            | Causa probable                                              | Qué hacer                                                 |
| --------------------------------------------------- | ----------------------------------------------------------- | ---------------------------------------------------------- |
| `Invalid bitstream, could not find a sync word`   | El `.bin` conserva la cabecera del `.bit`               | Repite `bit2bin.py` y revisa con `hexdump`             |
| `Direct firmware load ... error -2`               | El nombre no coincide con `firmware-name`                 | Copia el `.bin` con el nombre exacto                     |
| `devmem` o el programa se cuelga                  | La PL no está cargada                                      | Revisa `fpga0/state` y `dmesg`                         |
| `open /dev/mem: Permission denied`                | Falta `sudo`                                              | Ejecuta con `sudo`                                       |
| `/proc/iomem` muestra solo ceros                  | Falta `sudo`                                              | `sudo grep -i "system ram" /proc/iomem`                  |
| `Kernel panic ... System is deadlocked on memory` | El *rootfs* está dentro de `image.ub` y no cabe en RAM | Usa el tipo de rootfs EXT4 del BSP                         |
| `undefined reference to xStreamBuffer...`         | El BSP de FreeRTOS no incluye *stream buffers*            | Usa la versión con cola (`xQueue`)                      |
| Timeout de la DMA con `SR=0x...01`                | El canal está detenido                                     | Revisa el reset de la DMA y las conexiones AXI del diseño |

## Archivo revisado, corregido y completado por:

**Julian Ramirez Duque**

**Estefania Zapata Valderrama**

**Manuela Guisao Sepulveda**