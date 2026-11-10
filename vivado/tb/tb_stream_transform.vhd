library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_stream_transform is
end tb_stream_transform;

architecture Behavioral of tb_stream_transform is
    signal aclk          : std_logic := '0';
    signal aresetn       : std_logic := '0';

    -- Slave interface
    signal s_axis_tdata  : std_logic_vector(31 downto 0) := (others => '0');
    signal s_axis_tkeep  : std_logic_vector(3 downto 0)  := "1111";
    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tready : std_logic;
    signal s_axis_tlast  : std_logic := '0';

    -- Master interface
    signal m_axis_tdata  : std_logic_vector(31 downto 0);
    signal m_axis_tkeep  : std_logic_vector(3 downto 0);
    signal m_axis_tvalid : std_logic;
    signal m_axis_tready : std_logic := '1';
    signal m_axis_tlast  : std_logic;

    constant CLK_PERIOD : time := 10 ns;
    signal sim_done : boolean := false;

    procedure send_word(
        val_in         : in  natural;
        last_in        : in  std_logic;
        keep_in        : in  std_logic_vector(3 downto 0);
        signal clk     : in  std_logic;
        signal s_data  : out std_logic_vector(31 downto 0);
        signal s_keep  : out std_logic_vector(3 downto 0);
        signal s_last  : out std_logic;
        signal s_valid : out std_logic;
        signal s_ready : in  std_logic
    ) is
    begin
        wait until falling_edge(clk);
        s_data  <= std_logic_vector(to_unsigned(val_in, 32));
        s_last  <= last_in;
        s_keep  <= keep_in;
        s_valid <= '1';
        loop
            wait until rising_edge(clk);
            if s_ready = '1' then
                exit;
            end if;
        end loop;
        wait until falling_edge(clk);
        s_valid <= '0';
    end procedure;

begin

    dut : entity work.stream_transform
        port map (
            aclk          => aclk,
            aresetn       => aresetn,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tkeep  => s_axis_tkeep,
            s_axis_tvalid => s_axis_tvalid,
            s_axis_tready => s_axis_tready,
            s_axis_tlast  => s_axis_tlast,
            m_axis_tdata  => m_axis_tdata,
            m_axis_tkeep  => m_axis_tkeep,
            m_axis_tvalid => m_axis_tvalid,
            m_axis_tready => m_axis_tready,
            m_axis_tlast  => m_axis_tlast
        );

    -- Clock generation
    clk_process : process
    begin
        while not sim_done loop
            aclk <= '0';
            wait for CLK_PERIOD / 2;
            aclk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    -- Stimulus and verification process
    stim_proc : process
    begin
        -- Reset phase (active low)
        aresetn <= '0';
        m_axis_tready <= '1';
        s_axis_tvalid <= '0';
        wait for 3 * CLK_PERIOD;
        assert m_axis_tvalid = '0' report "Error: valid should be '0' on reset" severity failure;

        wait until falling_edge(aclk);
        aresetn <= '1';
        wait for 2 * CLK_PERIOD;

        -- -------------------------------------------------------------
        -- Test 1: Value 0 (Even: 0 - 2 = 0xFFFFFFFE = 4294967294)
        -- -------------------------------------------------------------
        send_word(0, '0', "1111", aclk, s_axis_tdata, s_axis_tkeep, s_axis_tlast, s_axis_tvalid, s_axis_tready);
        wait until rising_edge(aclk) and m_axis_tvalid = '1';
        assert m_axis_tdata = x"FFFFFFFE"
            report "Error: Test 0 failed, expected 0xFFFFFFFE, got " & integer'image(to_integer(unsigned(m_axis_tdata)))
            severity failure;
        assert m_axis_tkeep = "1111" report "Error: tkeep altered" severity failure;
        assert m_axis_tlast = '0' report "Error: tlast altered" severity failure;

        -- -------------------------------------------------------------
        -- Test 2: Value 1 (Odd: 1 + 5 = 6)
        -- -------------------------------------------------------------
        send_word(1, '0', "1111", aclk, s_axis_tdata, s_axis_tkeep, s_axis_tlast, s_axis_tvalid, s_axis_tready);
        wait until rising_edge(aclk) and m_axis_tvalid = '1';
        assert unsigned(m_axis_tdata) = 6
            report "Error: Test 1 failed, expected 6, got " & integer'image(to_integer(unsigned(m_axis_tdata)))
            severity failure;

        -- -------------------------------------------------------------
        -- Test 3: Value 2 (Even: 2 - 2 = 0)
        -- -------------------------------------------------------------
        send_word(2, '0', "1111", aclk, s_axis_tdata, s_axis_tkeep, s_axis_tlast, s_axis_tvalid, s_axis_tready);
        wait until rising_edge(aclk) and m_axis_tvalid = '1';
        assert unsigned(m_axis_tdata) = 0
            report "Error: Test 2 failed, expected 0, got " & integer'image(to_integer(unsigned(m_axis_tdata)))
            severity failure;

        -- -------------------------------------------------------------
        -- Test 4: Value 3 with tlast = '1' (Odd: 3 + 5 = 8)
        -- -------------------------------------------------------------
        send_word(3, '1', "1011", aclk, s_axis_tdata, s_axis_tkeep, s_axis_tlast, s_axis_tvalid, s_axis_tready);
        wait until rising_edge(aclk) and m_axis_tvalid = '1';
        assert unsigned(m_axis_tdata) = 8
            report "Error: Test 3 failed, expected 8, got " & integer'image(to_integer(unsigned(m_axis_tdata)))
            severity failure;
        assert m_axis_tlast = '1' report "Error: tlast should be '1'" severity failure;
        assert m_axis_tkeep = "1011" report "Error: tkeep should be 1011" severity failure;

        -- -------------------------------------------------------------
        -- Test 5: Backpressure verification (m_axis_tready = '0')
        -- -------------------------------------------------------------
        wait until falling_edge(aclk);
        m_axis_tready <= '0';
        s_axis_tdata  <= std_logic_vector(to_unsigned(10, 32)); -- Even: 10 - 2 = 8
        s_axis_tlast  <= '0';
        s_axis_tkeep  <= "1111";
        s_axis_tvalid <= '1';

        -- First word enters register because output register was previously acknowledged
        wait until rising_edge(aclk);
        -- Now output has valid data, but downstream is NOT ready
        wait until falling_edge(aclk);
        s_axis_tdata <= std_logic_vector(to_unsigned(11, 32)); -- Next word
        wait for 1 ns;
        -- While valid is high and tready is low, s_axis_tready MUST be '0'
        assert s_axis_tready = '0'
            report "Error: s_axis_tready should be '0' when downstream exerts backpressure!"
            severity failure;

        -- Hold for 3 clock cycles to ensure data does not change or drop
        wait for 3 * CLK_PERIOD;
        assert m_axis_tvalid = '1' and unsigned(m_axis_tdata) = 8
            report "Error: output word corrupted during backpressure" severity failure;
        assert s_axis_tready = '0'
            report "Error: s_axis_tready unexpectedly asserted during backpressure" severity failure;

        -- Now release backpressure
        wait until falling_edge(aclk);
        m_axis_tready <= '1';
        wait until rising_edge(aclk);
        -- The next word should now be accepted
        assert s_axis_tready = '1' report "Error: s_axis_tready failed to reassert after backpressure released" severity failure;

        wait until falling_edge(aclk);
        s_axis_tvalid <= '0';
        wait until rising_edge(aclk) and m_axis_tvalid = '1';
        -- The second word (11 + 5 = 16) should now emerge
        assert unsigned(m_axis_tdata) = 16
            report "Error: second word after backpressure incorrect, expected 16, got " & integer'image(to_integer(unsigned(m_axis_tdata)))
            severity failure;

        report "SUCCESS: tb_stream_transform passed all arithmetic and backpressure tests.";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
