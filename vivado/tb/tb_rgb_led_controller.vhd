----------------------------------------------------------------------------------
-- tb_rgb_led_controller.vhd
--
-- Verifica:
--   1. Reset: LEDs apagados.
--   2. Color y enable: se muestra el color configurado.
--   3. Parpadeo: conmuta cada period_ms (semiperiodo).
--   4. period_ms = 0 se trata como 1 ms.
--   5. Saturacion de period_ms por encima de MAX_PERIOD_MS.
--
-- Se usa CLK_FREQ_HZ = 1000 para que CLK_PER_MS = 1 y la simulacion sea corta.
-- Nivel: EJECUTADO con GHDL (--std=08).
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_rgb_led_controller is
end tb_rgb_led_controller;

architecture Behavioral of tb_rgb_led_controller is
    constant CLK_PERIOD : time := 10 ns;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '0';
    signal enable    : std_logic := '0';
    signal period_ms : std_logic_vector(15 downto 0) := (others => '0');
    signal color     : std_logic_vector(5 downto 0) := (others => '0');
    signal rgb_led4  : std_logic_vector(2 downto 0);
    signal rgb_led5  : std_logic_vector(2 downto 0);
    signal sim_done  : boolean := false;
begin

    dut : entity work.rgb_led_controller
        generic map (
            CLK_FREQ_HZ   => 1000,
            MAX_PERIOD_MS => 10
        )
        port map (
            clk       => clk,
            rst       => rst,
            enable    => enable,
            period_ms => period_ms,
            color     => color,
            rgb_led4  => rgb_led4,
            rgb_led5  => rgb_led5
        );

    clk_process : process
    begin
        while not sim_done loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    stim_proc : process
    begin
        -- 1. Reset
        rst <= '0';
        enable <= '0';
        wait for 3 * CLK_PERIOD;
        assert rgb_led4 = "000" report "Reset: rgb_led4 must be off" severity failure;
        assert rgb_led5 = "000" report "Reset: rgb_led5 must be off" severity failure;

        wait until falling_edge(clk);
        rst <= '1';
        wait for 2 * CLK_PERIOD;

        -- 2. Color + enable. color(2:0)=LD4=101, color(5:3)=LD5=010.
        enable    <= '1';
        period_ms <= std_logic_vector(to_unsigned(2, 16));
        color     <= "010101";
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "101" report "Enable: LD4 color mismatch" severity failure;
        assert rgb_led5 = "010" report "Enable: LD5 color mismatch" severity failure;

        -- 3. Semi-periodo de 2 ciclos (CLK_PER_MS=1): a los 2 ciclos se apaga.
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "000" report "Blink: LD4 should be off after one period" severity failure;
        assert rgb_led5 = "000" report "Blink: LD5 should be off after one period" severity failure;

        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "101" report "Blink: LD4 should be on again" severity failure;
        assert rgb_led5 = "010" report "Blink: LD5 should be on again" severity failure;

        -- 4. enable=0 apaga inmediatamente sin perder el color.
        enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "000" report "Disable: LD4 must be off" severity failure;
        assert rgb_led5 = "000" report "Disable: LD5 must be off" severity failure;

        -- 5. period_ms=0 -> 1 ms (1 ciclo con este generic).
        enable    <= '1';
        period_ms <= (others => '0');
        color     <= "000111";
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "111" report "Period 0: LD4 should start on" severity failure;

        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "000" report "Period 0: LD4 should toggle every 1 ms" severity failure;

        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "111" report "Period 0: LD4 should toggle back on" severity failure;

        -- 6. period_ms=100 con MAX_PERIOD_MS=10 -> se satura a 10 ciclos.
        period_ms <= std_logic_vector(to_unsigned(100, 16));
        color     <= "000001";
        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "001" report "Saturation: LD4 should start on" severity failure;

        for i in 1 to 9 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;
        assert rgb_led4 = "001" report "Saturation: LD4 must remain on before 10 cycles" severity failure;

        wait until rising_edge(clk);
        wait for 1 ns;
        assert rgb_led4 = "000" report "Saturation: LD4 must turn off after 10 cycles" severity failure;

        report "SUCCESS: tb_rgb_led_controller passed reset, color, blink, period=0 and saturation checks.";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
