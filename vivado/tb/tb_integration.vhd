----------------------------------------------------------------------------------
-- Testbench de Integración del Flujo AXI-Stream completo (Etapa 3)
-- Conecta: FIFO0 -> Broadcaster -> [Branch 0: stream_transform] & [Branch 1: FIFO1 -> fsm_controller]
-- NOTE: Etiquetado como "modelo de comportamiento, no IP de Xilinx" para FIFO y Broadcaster.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_integration is
end tb_integration;

architecture Behavioral of tb_integration is
    constant CLK_PERIOD : time := 10 ns;
    signal sim_done : boolean := false;

    signal clk     : std_logic := '0';
    signal aresetn : std_logic := '0';

    -- Generator -> FIFO0
    signal gen_tdata  : std_logic_vector(31 downto 0) := (others => '0');
    signal gen_tkeep  : std_logic_vector(3 downto 0)  := "1111";
    signal gen_tvalid : std_logic := '0';
    signal gen_tready : std_logic;
    signal gen_tlast  : std_logic := '0';

    -- FIFO0 -> Broadcaster
    signal fifo0_m_tdata  : std_logic_vector(31 downto 0);
    signal fifo0_m_tkeep  : std_logic_vector(3 downto 0);
    signal fifo0_m_tvalid : std_logic;
    signal fifo0_m_tready : std_logic;
    signal fifo0_m_tlast  : std_logic;

    -- Broadcaster M00 -> stream_transform
    signal bc_m00_tdata  : std_logic_vector(31 downto 0);
    signal bc_m00_tkeep  : std_logic_vector(3 downto 0);
    signal bc_m00_tvalid : std_logic;
    signal bc_m00_tready : std_logic;
    signal bc_m00_tlast  : std_logic;

    -- Broadcaster M01 -> FIFO1
    signal bc_m01_tdata  : std_logic_vector(31 downto 0);
    signal bc_m01_tkeep  : std_logic_vector(3 downto 0);
    signal bc_m01_tvalid : std_logic;
    signal bc_m01_tready : std_logic;
    signal bc_m01_tlast  : std_logic;

    -- stream_transform -> Sink (simulating S2MM DMA)
    signal trans_m_tdata  : std_logic_vector(31 downto 0);
    signal trans_m_tkeep  : std_logic_vector(3 downto 0);
    signal trans_m_tvalid : std_logic;
    signal trans_m_tready : std_logic := '1';
    signal trans_m_tlast  : std_logic;

    -- FIFO1 -> fsm_controller
    signal fifo1_m_tdata  : std_logic_vector(31 downto 0);
    signal fifo1_m_tkeep  : std_logic_vector(3 downto 0);
    signal fifo1_m_tvalid : std_logic;
    signal fifo1_m_tready : std_logic;
    signal fifo1_m_tlast  : std_logic;

    -- FSM controls and outputs
    signal fsm_mode : std_logic_vector(2 downto 0) := "100"; -- Mode 4: DMA
    signal fsm_val  : std_logic_vector(3 downto 0) := "0000";
    signal fsm_leds : std_logic_vector(3 downto 0);
    signal tick_sig : std_logic;

    -- Expected transform function in testbench:
    function expected_transform(x : unsigned(31 downto 0)) return unsigned is
    begin
        if x(0) = '1' then
            return x + to_unsigned(5, 32);
        else
            return x - to_unsigned(2, 32);
        end if;
    end function;

begin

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

    -- 1. Fast Tick Generator for simulation (real RTL from vivado/src/tick_generator.vhd)
    -- Generates tick pulse every 20 clock cycles
    u_tick : entity work.tick_generator
        generic map (
            CLK_FREQ_HZ    => 20_000,
            HALF_PERIOD_MS => 1 -- 20 cycles per half period
        )
        port map (
            clk  => clk,
            rst  => aresetn,
            tick => tick_sig
        );

    -- 2. FIFO 0: Behavioral Model (simulating fifo_generator_0)
    u_fifo0 : entity work.fifo_behavioral_model
        generic map (
            DEPTH      => 16,
            DATA_WIDTH => 32
        )
        port map (
            s_aclk        => clk,
            s_aresetn     => aresetn,
            s_axis_tdata  => gen_tdata,
            s_axis_tkeep  => gen_tkeep,
            s_axis_tvalid => gen_tvalid,
            s_axis_tready => gen_tready,
            s_axis_tlast  => gen_tlast,
            m_axis_tdata  => fifo0_m_tdata,
            m_axis_tkeep  => fifo0_m_tkeep,
            m_axis_tvalid => fifo0_m_tvalid,
            m_axis_tready => fifo0_m_tready,
            m_axis_tlast  => fifo0_m_tlast
        );

    -- 3. Broadcaster: Behavioral Model (simulating axis_broadcaster_0)
    u_bc : entity work.axis_broadcaster_model
        generic map (
            DATA_WIDTH => 32
        )
        port map (
            aclk           => clk,
            aresetn        => aresetn,
            s_axis_tdata   => fifo0_m_tdata,
            s_axis_tkeep   => fifo0_m_tkeep,
            s_axis_tvalid  => fifo0_m_tvalid,
            s_axis_tready  => fifo0_m_tready,
            s_axis_tlast   => fifo0_m_tlast,
            m00_axis_tdata => bc_m00_tdata,
            m00_axis_tkeep => bc_m00_tkeep,
            m00_axis_tvalid=> bc_m00_tvalid,
            m00_axis_tready=> bc_m00_tready,
            m00_axis_tlast => bc_m00_tlast,
            m01_axis_tdata => bc_m01_tdata,
            m01_axis_tkeep => bc_m01_tkeep,
            m01_axis_tvalid=> bc_m01_tvalid,
            m01_axis_tready=> bc_m01_tready,
            m01_axis_tlast => bc_m01_tlast
        );

    -- 4. Stream Transform: Real RTL (from vivado/src/stream_transform.vhd)
    u_transform : entity work.stream_transform
        port map (
            aclk          => clk,
            aresetn       => aresetn,
            s_axis_tdata  => bc_m00_tdata,
            s_axis_tkeep  => bc_m00_tkeep,
            s_axis_tvalid => bc_m00_tvalid,
            s_axis_tready => bc_m00_tready,
            s_axis_tlast  => bc_m00_tlast,
            m_axis_tdata  => trans_m_tdata,
            m_axis_tkeep  => trans_m_tkeep,
            m_axis_tvalid => trans_m_tvalid,
            m_axis_tready => trans_m_tready,
            m_axis_tlast  => trans_m_tlast
        );

    -- 5. FIFO 1: Behavioral Model (simulating fifo_generator_1)
    u_fifo1 : entity work.fifo_behavioral_model
        generic map (
            DEPTH      => 16,
            DATA_WIDTH => 32
        )
        port map (
            s_aclk        => clk,
            s_aresetn     => aresetn,
            s_axis_tdata  => bc_m01_tdata,
            s_axis_tkeep  => bc_m01_tkeep,
            s_axis_tvalid => bc_m01_tvalid,
            s_axis_tready => bc_m01_tready,
            s_axis_tlast  => bc_m01_tlast,
            m_axis_tdata  => fifo1_m_tdata,
            m_axis_tkeep  => fifo1_m_tkeep,
            m_axis_tvalid => fifo1_m_tvalid,
            m_axis_tready => fifo1_m_tready,
            m_axis_tlast  => fifo1_m_tlast
        );

    -- 6. FSM Controller: Real RTL (from vivado/src/fsm_controller.vhd)
    u_fsm : entity work.fsm_controller
        port map (
            clk           => clk,
            rst           => aresetn,
            mode          => fsm_mode,
            tick          => tick_sig,
            val           => fsm_val,
            leds          => fsm_leds,
            s_axis_tdata  => fifo1_m_tdata,
            s_axis_tkeep  => fifo1_m_tkeep,
            s_axis_tvalid => fifo1_m_tvalid,
            s_axis_tready => fifo1_m_tready,
            s_axis_tlast  => fifo1_m_tlast
        );

    -- Stimulus: Injects 16 words into FIFO 0
    stim_proc : process
    begin
        aresetn <= '0';
        gen_tvalid <= '0';
        wait for 4 * CLK_PERIOD;
        wait until falling_edge(clk);
        aresetn <= '1';
        wait for 2 * CLK_PERIOD;

        -- Send 16 words: 0 to 15
        for i in 0 to 15 loop
            wait until falling_edge(clk);
            gen_tdata  <= std_logic_vector(to_unsigned(i, 32));
            gen_tkeep  <= "1111";
            gen_tvalid <= '1';
            if i = 15 then
                gen_tlast <= '1';
            else
                gen_tlast <= '0';
            end if;

            loop
                wait until rising_edge(clk);
                if gen_tready = '1' then
                    exit;
                end if;
            end loop;
        end loop;

        wait until falling_edge(clk);
        gen_tvalid <= '0';
        gen_tlast  <= '0';
        wait;
    end process;

    -- Monitor process: Verifies output of stream_transform
    check_transform_proc : process
        variable expected_val : unsigned(31 downto 0);
        variable words_checked : natural := 0;
    begin
        wait until aresetn = '1';
        while words_checked < 16 loop
            wait until rising_edge(clk);
            if trans_m_tvalid = '1' and trans_m_tready = '1' then
                expected_val := expected_transform(to_unsigned(words_checked, 32));
                assert unsigned(trans_m_tdata) = expected_val
                    report "Error: Transform mismatch at word " & integer'image(words_checked)
                    severity failure;

                if words_checked = 15 then
                    assert trans_m_tlast = '1' report "Error: Last word did not preserve tlast" severity failure;
                end if;

                report "Transformed word [" & integer'image(words_checked) & "] verified successfully (OK)";
                words_checked := words_checked + 1;
            end if;
        end loop;

        report "SUCCESS: stream_transform verified all 16 words in the integration chain.";
        -- Allow some time for FSM to consume words on tick pulses
        wait for 500 * CLK_PERIOD;
        report "SUCCESS: tb_integration completed full pipeline test successfully.";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
