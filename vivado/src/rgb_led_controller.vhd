----------------------------------------------------------------------------------
-- rgb_led_controller.vhd
--
-- Controla los dos LEDs RGB de la Digilent Arty Z7-20:
--   LD4 -> rgb_led4(0)=R, rgb_led4(1)=G, rgb_led4(2)=B
--   LD5 -> rgb_led5(0)=R, rgb_led5(1)=G, rgb_led5(2)=B
--
-- El color y el semiperiodo de parpadeo llegan desde el IP AXI-Lite
-- RegisterControl_leds:
--   period_ms : semiperiodo en ms (1 .. MAX_PERIOD_MS). 0 se trata como 1 ms.
--   color     : color(2:0) = LD4 (bit0=R, bit1=G, bit2=B),
--               color(5:3) = LD5 (bit3=R, bit4=G, bit5=B)
--   enable    : '1' = parpadea con el color indicado, '0' = LEDs apagados
--
-- El LED conmuta cada period_ms milisegundos (semiperiodo), igual que la
-- convención de tick_generator. Un period_ms de 500 ms produce 1 Hz de
-- parpadeo (encendido 500 ms, apagado 500 ms).
--
-- rst es activo en bajo (compatible con peripheral_aresetn del PS7).
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity rgb_led_controller is
    generic (
        -- Reloj de entrada. En el Block Design es FCLK_CLK0 = 100 MHz.
        CLK_FREQ_HZ   : positive := 100_000_000;
        -- Limite superior de period_ms. 40 000 ms * 100 000 ciclos/ms
        -- = 4 000 000 000 < 2^32, por lo que el contador de 32 bits no
        -- desborda.
        MAX_PERIOD_MS : positive := 40_000
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;                      -- activo en bajo
        enable    : in  std_logic;
        period_ms : in  std_logic_vector(15 downto 0);
        color     : in  std_logic_vector(5 downto 0);
        rgb_led4  : out std_logic_vector(2 downto 0);   -- bit0=R, bit1=G, bit2=B
        rgb_led5  : out std_logic_vector(2 downto 0)    -- bit0=R, bit1=G, bit2=B
    );
end rgb_led_controller;

architecture Behavioral of rgb_led_controller is
    -- Ciclos de reloj por milisegundo (100 MHz -> 100 000).
    constant CLK_PER_MS : positive := CLK_FREQ_HZ / 1000;

    signal period_cycles : unsigned(31 downto 0) := (others => '0');
    signal period_limit  : unsigned(31 downto 0) := (others => '0');
    signal counter       : unsigned(31 downto 0) := (others => '0');
    signal period_prev   : unsigned(15 downto 0) := (others => '0');
    -- lit = '1' -> se muestra el color; lit = '0' -> LEDs apagados.
    signal lit           : std_logic := '1';
begin

    -- Calculo registrado del numero de ciclos del semiperiodo.
    -- Se registra para que la multiplicacion (DSP48) no quede en el mismo
    -- camino combinacional que la comparacion de 32 bits del contador.
    period_calc : process(clk)
        variable p : unsigned(31 downto 0);
        variable c : unsigned(63 downto 0);
    begin
        if rising_edge(clk) then
            p := resize(unsigned(period_ms), 32);

            if p = 0 then
                p := to_unsigned(1, 32);
            elsif p > to_unsigned(MAX_PERIOD_MS, 32) then
                p := to_unsigned(MAX_PERIOD_MS, 32);
            end if;

            -- CLK_PER_MS * p <= 100_000 * 40_000 = 4e9 < 2^32.
            c := to_unsigned(CLK_PER_MS, 32) * p;
            period_cycles <= resize(c, 32);
            period_limit  <= resize(c, 32) - 1;
        end if;
    end process period_calc;

    blink : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '0' then
                counter     <= (others => '0');
                period_prev <= (others => '0');
                lit         <= '1';
            else
                if enable = '0' then
                    -- Apagado: contador a cero y el proximo encendido
                    -- empieza con el color visible.
                    counter     <= (others => '0');
                    lit         <= '1';
                    period_prev <= unsigned(period_ms);
                elsif unsigned(period_ms) /= period_prev then
                    -- Si el software cambia el periodo, reiniciar la cuenta
                    -- y esperar al siguiente ciclo para no conmutar de
                    -- inmediato por comparar con el contador anterior.
                    period_prev <= unsigned(period_ms);
                    counter     <= (others => '0');
                elsif counter >= period_limit then
                    counter <= (others => '0');
                    lit     <= not lit;
                else
                    counter <= counter + 1;
                end if;
            end if;
        end if;
    end process blink;

    -- Los LEDs RGB de la Arty Z7-20 son activos en alto.
    rgb_led4 <= color(2 downto 0) when (enable = '1' and lit = '1') else "000";
    rgb_led5 <= color(5 downto 3) when (enable = '1' and lit = '1') else "000";

end Behavioral;
