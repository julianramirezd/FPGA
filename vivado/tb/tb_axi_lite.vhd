library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_axi_lite is
end tb_axi_lite;

architecture Behavioral of tb_axi_lite is
    constant C_S_AXI_DATA_WIDTH : integer := 32;
    constant C_S_AXI_ADDR_WIDTH : integer := 4;

    signal aclk    : std_logic := '0';
    signal aresetn : std_logic := '0';

    -- Outputs from IP to FSM
    signal mode : std_logic_vector(2 downto 0);
    signal val  : std_logic_vector(3 downto 0);

    -- Outputs from IP to RGB LED controller
    signal rgb_period : std_logic_vector(15 downto 0);
    signal rgb_color  : std_logic_vector(5 downto 0);
    signal rgb_enable : std_logic;

    -- AXI-Lite write address channel
    signal awaddr  : std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal awprot  : std_logic_vector(2 downto 0) := "000";
    signal awvalid : std_logic := '0';
    signal awready : std_logic;

    -- AXI-Lite write data channel
    signal wdata   : std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0) := (others => '0');
    signal wstrb   : std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0) := (others => '0');
    signal wvalid  : std_logic := '0';
    signal wready  : std_logic;

    -- AXI-Lite write response channel
    signal bresp   : std_logic_vector(1 downto 0);
    signal bvalid  : std_logic;
    signal bready  : std_logic := '0';

    -- AXI-Lite read address channel
    signal araddr  : std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal arprot  : std_logic_vector(2 downto 0) := "000";
    signal arvalid : std_logic := '0';
    signal arready : std_logic;

    -- AXI-Lite read data channel
    signal rdata   : std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
    signal rresp   : std_logic_vector(1 downto 0);
    signal rvalid  : std_logic;
    signal rready  : std_logic := '0';

    constant CLK_PERIOD : time := 10 ns;
    signal sim_done : boolean := false;

    -- Helper procedure for AXI-Lite write transaction
    procedure axi_write(
        addr_in        : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        data_in        : in  std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        strb_in        : in  std_logic_vector(3 downto 0);
        signal clk     : in  std_logic;
        signal s_awaddr  : out std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        signal s_awvalid : out std_logic;
        signal s_awready : in  std_logic;
        signal s_wdata   : out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        signal s_wstrb   : out std_logic_vector(3 downto 0);
        signal s_wvalid  : out std_logic;
        signal s_wready  : in  std_logic;
        signal s_bresp   : in  std_logic_vector(1 downto 0);
        signal s_bvalid  : in  std_logic;
        signal s_bready  : out std_logic
    ) is
    begin
        wait until falling_edge(clk);
        s_awaddr  <= addr_in;
        s_awvalid <= '1';
        s_wdata   <= data_in;
        s_wstrb   <= strb_in;
        s_wvalid  <= '1';
        s_bready  <= '1';

        -- Wait for address and data handshakes
        loop
            wait until rising_edge(clk);
            if s_awready = '1' then
                s_awvalid <= '0';
            end if;
            if s_wready = '1' then
                s_wvalid <= '0';
            end if;
            if s_bvalid = '1' then
                assert s_bresp = "00" report "Error: AXI write response was not OKAY (00)" severity failure;
                exit;
            end if;
        end loop;

        wait until falling_edge(clk);
        s_awvalid <= '0';
        s_wvalid  <= '0';
        s_bready  <= '0';
    end procedure;

    -- Helper procedure for AXI-Lite read transaction
    procedure axi_read(
        addr_in        : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        signal clk     : in  std_logic;
        signal s_araddr  : out std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        signal s_arvalid : out std_logic;
        signal s_arready : in  std_logic;
        signal s_rdata   : in  std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        signal s_rresp   : in  std_logic_vector(1 downto 0);
        signal s_rvalid  : in  std_logic;
        signal s_rready  : out std_logic;
        variable data_out: out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0)
    ) is
    begin
        wait until falling_edge(clk);
        s_araddr  <= addr_in;
        s_arvalid <= '1';
        s_rready  <= '1';

        loop
            wait until rising_edge(clk);
            if s_arready = '1' then
                s_arvalid <= '0';
            end if;
            if s_rvalid = '1' then
                assert s_rresp = "00" report "Error: AXI read response was not OKAY (00)" severity failure;
                data_out := s_rdata;
                exit;
            end if;
        end loop;

        wait until falling_edge(clk);
        s_arvalid <= '0';
        s_rready  <= '0';
    end procedure;

begin

    dut : entity work.RegisterControl_leds_v1_0
        generic map (
            C_S00_AXI_DATA_WIDTH => C_S_AXI_DATA_WIDTH,
            C_S00_AXI_ADDR_WIDTH => C_S_AXI_ADDR_WIDTH
        )
        port map (
            mode            => mode,
            val             => val,
            rgb_period      => rgb_period,
            rgb_color       => rgb_color,
            rgb_enable      => rgb_enable,
            s00_axi_aclk    => aclk,
            s00_axi_aresetn => aresetn,
            s00_axi_awaddr  => awaddr,
            s00_axi_awprot  => awprot,
            s00_axi_awvalid => awvalid,
            s00_axi_awready => awready,
            s00_axi_wdata   => wdata,
            s00_axi_wstrb   => wstrb,
            s00_axi_wvalid  => wvalid,
            s00_axi_wready  => wready,
            s00_axi_bresp   => bresp,
            s00_axi_bvalid  => bvalid,
            s00_axi_bready  => bready,
            s00_axi_araddr  => araddr,
            s00_axi_arprot  => arprot,
            s00_axi_arvalid => arvalid,
            s00_axi_arready => arready,
            s00_axi_rdata   => rdata,
            s00_axi_rresp   => rresp,
            s00_axi_rvalid  => rvalid,
            s00_axi_rready  => rready
        );

    -- Clock process
    clk_proc : process
    begin
        while not sim_done loop
            aclk <= '0';
            wait for CLK_PERIOD / 2;
            aclk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    stim_proc : process
        variable rdata_v : std_logic_vector(31 downto 0);
    begin
        -- Reset phase
        aresetn <= '0';
        wait for 3 * CLK_PERIOD;
        assert mode = "000" report "Error: initial mode should be 000" severity failure;
        assert val  = "0000" report "Error: initial val should be 0000" severity failure;
        assert rgb_period = x"0000" report "Error: initial rgb_period should be 0" severity failure;
        assert rgb_color  = "000000" report "Error: initial rgb_color should be 0" severity failure;
        assert rgb_enable = '0' report "Error: initial rgb_enable should be 0" severity failure;

        wait until falling_edge(aclk);
        aresetn <= '1';
        wait for 2 * CLK_PERIOD;

        -- -------------------------------------------------------------
        -- Test 1: Write MODE = 2 (LEFT) to offset 0x00
        -- -------------------------------------------------------------
        report "Writing MODE = 2 (offset 0x00)...";
        axi_write("0000", x"00000002", "1111", aclk,
                  awaddr, awvalid, awready,
                  wdata, wstrb, wvalid, wready,
                  bresp, bvalid, bready);
        wait for 1 ns;
        assert mode = "010" report "Error: mode output did not update to 2" severity failure;

        -- Read back offset 0x00
        axi_read("0000", aclk, araddr, arvalid, arready, rdata, rresp, rvalid, rready, rdata_v);
        assert rdata_v = x"00000002" report "Error: read back from offset 0x00 failed" severity failure;

        -- -------------------------------------------------------------
        -- Test 2: Write VALUE = 0x0D (13) to offset 0x04
        -- -------------------------------------------------------------
        report "Writing VALUE = 0x0D (offset 0x04)...";
        axi_write("0100", x"0000000D", "1111", aclk,
                  awaddr, awvalid, awready,
                  wdata, wstrb, wvalid, wready,
                  bresp, bvalid, bready);
        wait for 1 ns;
        assert val = "1101" report "Error: val output did not update to 0xD" severity failure;

        -- Read back offset 0x04
        axi_read("0100", aclk, araddr, arvalid, arready, rdata, rresp, rvalid, rready, rdata_v);
        assert rdata_v = x"0000000D" report "Error: read back from offset 0x04 failed" severity failure;

        -- -------------------------------------------------------------
        -- Test 3: Test Write Strobes (WSTRB = 0001, update only lowest byte)
        -- -------------------------------------------------------------
        report "Testing WSTRB on offset 0x00 (MODE = 4)...";
        axi_write("0000", x"FFFF0004", "0001", aclk,
                  awaddr, awvalid, awready,
                  wdata, wstrb, wvalid, wready,
                  bresp, bvalid, bready);
        wait for 1 ns;
        assert mode = "100" report "Error: mode output did not update to 4" severity failure;

        axi_read("0000", aclk, araddr, arvalid, arready, rdata, rresp, rvalid, rready, rdata_v);
        -- Upper bytes should remain 00 because WSTRB was 0001
        assert rdata_v = x"00000004" report "Error: WSTRB failed, upper bytes were overwritten" severity failure;

        -- -------------------------------------------------------------
        -- Test 4: RGB period at offset 0x08
        -- -------------------------------------------------------------
        report "Writing RGB_PERIOD = 500 ms (offset 0x08)...";
        axi_write("1000", x"000001F4", "1111", aclk,
                  awaddr, awvalid, awready,
                  wdata, wstrb, wvalid, wready,
                  bresp, bvalid, bready);
        wait for 1 ns;
        assert rgb_period = x"01F4" report "Error: rgb_period did not update to 500" severity failure;

        axi_read("1000", aclk, araddr, arvalid, arready, rdata, rresp, rvalid, rready, rdata_v);
        assert rdata_v = x"000001F4" report "Error: read back from offset 0x08 failed" severity failure;

        -- -------------------------------------------------------------
        -- Test 5: RGB color + enable at offset 0x0C
        --   color = 0x2D (LD4=R+B, LD5=R+B), enable = bit 8
        -- -------------------------------------------------------------
        report "Writing RGB_COLOR = 0x2D + enable (offset 0x0C)...";
        axi_write("1100", x"0000012D", "1111", aclk,
                  awaddr, awvalid, awready,
                  wdata, wstrb, wvalid, wready,
                  bresp, bvalid, bready);
        wait for 1 ns;
        assert rgb_color = "101101" report "Error: rgb_color did not update to 0x2D" severity failure;
        assert rgb_enable = '1' report "Error: rgb_enable did not set" severity failure;

        axi_read("1100", aclk, araddr, arvalid, arready, rdata, rresp, rvalid, rready, rdata_v);
        assert rdata_v = x"0000012D" report "Error: read back from offset 0x0C failed" severity failure;

        -- Disable RGB while keeping the color.
        report "Disabling RGB (offset 0x0C, enable=0)...";
        axi_write("1100", x"0000002D", "1111", aclk,
                  awaddr, awvalid, awready,
                  wdata, wstrb, wvalid, wready,
                  bresp, bvalid, bready);
        wait for 1 ns;
        assert rgb_enable = '0' report "Error: rgb_enable did not clear" severity failure;
        assert rgb_color  = "101101" report "Error: rgb_color changed when disabling" severity failure;

        report "SUCCESS: tb_axi_lite passed all AXI-Lite read/write, strobe, RGB registers and OKAY response tests.";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
