library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_tick_generator is
end tb_tick_generator;

architecture Behavioral of tb_tick_generator is
    -- Small generics for fast and accurate cycle counting in simulation
    constant CLK_FREQ_HZ    : positive := 10_000;
    constant HALF_PERIOD_MS : positive := 1;
    -- Expected cycles per half-period = (10_000 / 1000) * 1 = 10 clock cycles
    constant EXPECTED_CYCLES : natural := 10;

    signal clk   : std_logic := '0';
    signal rst   : std_logic := '0';
    signal tick  : std_logic;

    constant CLK_PERIOD : time := 10 ns;
    signal sim_done : boolean := false;
begin

    -- Device Under Test
    dut : entity work.tick_generator
        generic map (
            CLK_FREQ_HZ    => CLK_FREQ_HZ,
            HALF_PERIOD_MS => HALF_PERIOD_MS
        )
        port map (
            clk  => clk,
            rst  => rst,
            tick => tick
        );

    -- Clock generation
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

    -- Stimulus and verification process
    stim_proc : process
        variable cycle_count : natural := 0;
        variable prev_tick   : std_logic := '0';
        variable transitions : natural := 0;
    begin
        -- Assert reset (active low)
        rst <= '0';
        wait for 3 * CLK_PERIOD;
        assert tick = '0' report "Error: tick should be '0' during reset" severity failure;

        -- Release reset
        wait until falling_edge(clk);
        rst <= '1';
        prev_tick := tick;

        -- Monitor tick toggle interval for 6 transitions (3 full periods)
        while transitions < 6 loop
            wait until rising_edge(clk);
            wait for 1 ns; -- allow delta delay for clock-synchronous assignments to propagate
            cycle_count := cycle_count + 1;

            if tick /= prev_tick then
                assert cycle_count = EXPECTED_CYCLES
                    report "Error: tick toggled at cycle " & integer'image(cycle_count) &
                           ", expected " & integer'image(EXPECTED_CYCLES)
                    severity failure;
                prev_tick := tick;
                cycle_count := 0;
                transitions := transitions + 1;
            end if;
        end loop;

        report "SUCCESS: tb_tick_generator passed all timing and reset checks.";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
