library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_fsm_controller is
end tb_fsm_controller;

architecture Behavioral of tb_fsm_controller is
    signal clk           : std_logic := '0';
    signal rst           : std_logic := '0';
    signal mode          : std_logic_vector(2 downto 0) := "000";
    signal tick          : std_logic := '0';
    signal val           : std_logic_vector(3 downto 0) := "0000";
    signal leds          : std_logic_vector(3 downto 0);

    signal s_axis_tdata  : std_logic_vector(31 downto 0) := (others => '0');
    signal s_axis_tkeep  : std_logic_vector(3 downto 0) := "1111";
    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tready : std_logic;
    signal s_axis_tlast  : std_logic := '0';

    constant CLK_PERIOD : time := 10 ns;
    signal sim_done : boolean := false;

    -- Helper procedure to produce one tick toggle with N cycles low and N cycles high
    procedure pulse_tick(signal t : out std_logic; signal c : in std_logic) is
    begin
        wait until falling_edge(c);
        t <= '1';
        wait until falling_edge(c);
        t <= '0';
    end procedure;

begin

    dut : entity work.fsm_controller
        port map (
            clk           => clk,
            rst           => rst,
            mode          => mode,
            tick          => tick,
            val           => val,
            leds          => leds,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tkeep  => s_axis_tkeep,
            s_axis_tvalid => s_axis_tvalid,
            s_axis_tready => s_axis_tready,
            s_axis_tlast  => s_axis_tlast
        );

    -- Clock generator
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
        -- Initial reset
        rst <= '0';
        mode <= "000";
        tick <= '0';
        val  <= "0000";
        s_axis_tvalid <= '0';
        wait for 3 * CLK_PERIOD;
        assert leds = "0000" report "Error: leds should be 0000 during reset" severity failure;

        -- Release reset
        wait until falling_edge(clk);
        rst <= '1';
        wait for 2 * CLK_PERIOD;

        -- -------------------------------------------------------------
        -- Test Mode 1 from reset: RIGHT must start with one LED on,
        -- not remain at 0000.
        -- -------------------------------------------------------------
        mode <= "001";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0001" report "Error: Mode 1 RIGHT did not start from 0000" severity failure;

        -- Return to IDLE and verify the normal IDLE value before the
        -- original RIGHT sequence continues below.
        mode <= "000";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0001" report "Error: Mode 0 IDLE failed" severity failure;

        -- -------------------------------------------------------------
        -- Test Mode 0: IDLE (Expect "0001" on rising edge of tick)
        -- -------------------------------------------------------------
        mode <= "000";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0001" report "Error: Mode 0 IDLE failed, expected 0001, got " & integer'image(to_integer(unsigned(leds))) severity failure;

        -- -------------------------------------------------------------
        -- Test Mode 1: RIGHT (shifts left in bits: 0001 -> 0010 -> 0100 -> 1000 -> 0001)
        -- -------------------------------------------------------------
        mode <= "001";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0010" report "Error: Mode 1 RIGHT step 1 failed, got " & integer'image(to_integer(unsigned(leds))) severity failure;

        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0100" report "Error: Mode 1 RIGHT step 2 failed" severity failure;

        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "1000" report "Error: Mode 1 RIGHT step 3 failed" severity failure;

        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0001" report "Error: Mode 1 RIGHT wrap-around failed" severity failure;

        -- -------------------------------------------------------------
        -- Test Mode 2: LEFT (shifts right in bits: 0001 -> 1000 -> 0100 -> 0010 -> 0001)
        -- -------------------------------------------------------------
        mode <= "010";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "1000" report "Error: Mode 2 LEFT wrap-around from 0001 failed" severity failure;

        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0100" report "Error: Mode 2 LEFT step 1 failed" severity failure;

        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0010" report "Error: Mode 2 LEFT step 2 failed" severity failure;

        -- -------------------------------------------------------------
        -- Test Mode 3: VALUE (copies val to leds)
        -- -------------------------------------------------------------
        mode <= "011";
        val  <= "1010";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "1010" report "Error: Mode 3 VALUE 1010 failed" severity failure;

        val <= "0101";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0101" report "Error: Mode 3 VALUE 0101 failed" severity failure;

        -- -------------------------------------------------------------
        -- Test Mode 4: DMA (consumes from stream, shows low 4 bits)
        -- -------------------------------------------------------------
        mode <= "100";
        s_axis_tdata  <= x"DEADBEE7";
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        tick <= '1';
        wait for 1 ns;
        -- Check handshake: s_axis_tready is asserted while tick='1' and tick_prev='0'
        assert s_axis_tready = '1' report "Error: Mode 4 tready should be high when tick rises before clk edge" severity failure;
        wait until rising_edge(clk);
        -- At this clock edge, the transfer occurs into led_reg
        wait until falling_edge(clk);
        tick <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0111" report "Error: Mode 4 DMA failed, expected 0111 (low nibble of 0x...7)" severity failure;

        s_axis_tdata  <= x"1234567C";
        wait until falling_edge(clk);
        tick <= '1';
        wait for 1 ns;
        assert s_axis_tready = '1' report "Error: Mode 4 tready step 2 failed" severity failure;
        wait until rising_edge(clk);
        wait until falling_edge(clk);
        tick <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "1100" report "Error: Mode 4 DMA failed, expected 1100 (low nibble of 0x...C)" severity failure;

        s_axis_tvalid <= '0';

        -- -------------------------------------------------------------
        -- Test Mode 2 from reset: LEFT must also start with one LED on.
        -- -------------------------------------------------------------
        rst <= '0';
        wait for 2 * CLK_PERIOD;
        wait until falling_edge(clk);
        rst <= '1';
        mode <= "010";
        wait until rising_edge(clk);
        pulse_tick(tick, clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert leds = "0001" report "Error: Mode 2 LEFT did not start from 0000" severity failure;

        report "SUCCESS: tb_fsm_controller passed all modes and handshake checks.";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
