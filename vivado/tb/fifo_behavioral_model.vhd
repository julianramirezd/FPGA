----------------------------------------------------------------------------------
-- Behavioral Model of AXI4-Stream FIFO (Depth 16)
-- NOTE: Modelo de comportamiento para simulación GHDL, NO es el IP cerrado de Xilinx.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity fifo_behavioral_model is
    generic (
        DEPTH : positive := 16;
        DATA_WIDTH : positive := 32
    );
    port (
        s_aclk    : in  std_logic;
        s_aresetn : in  std_logic;

        -- Slave stream
        s_axis_tdata  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        s_axis_tkeep  : in  std_logic_vector((DATA_WIDTH/8)-1 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- Master stream
        m_axis_tdata  : out std_logic_vector(DATA_WIDTH-1 downto 0);
        m_axis_tkeep  : out std_logic_vector((DATA_WIDTH/8)-1 downto 0);
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;
        m_axis_tlast  : out std_logic
    );
end fifo_behavioral_model;

architecture Behavioral of fifo_behavioral_model is
    type data_mem_t is array (0 to DEPTH-1) of std_logic_vector(DATA_WIDTH-1 downto 0);
    type keep_mem_t is array (0 to DEPTH-1) of std_logic_vector((DATA_WIDTH/8)-1 downto 0);
    type last_mem_t is array (0 to DEPTH-1) of std_logic;

    signal data_mem : data_mem_t := (others => (others => '0'));
    signal keep_mem : keep_mem_t := (others => (others => '1'));
    signal last_mem : last_mem_t := (others => '0');

    signal wr_ptr : natural range 0 to DEPTH-1 := 0;
    signal rd_ptr : natural range 0 to DEPTH-1 := 0;
    signal count  : natural range 0 to DEPTH := 0;

    signal full  : std_logic;
    signal empty : std_logic;
begin

    full  <= '1' when count = DEPTH else '0';
    empty <= '1' when count = 0 else '0';

    s_axis_tready <= not full;
    m_axis_tvalid <= not empty;

    m_axis_tdata <= data_mem(rd_ptr);
    m_axis_tkeep <= keep_mem(rd_ptr);
    m_axis_tlast <= last_mem(rd_ptr);

    process (s_aclk)
        variable write_en : boolean;
        variable read_en  : boolean;
    begin
        if rising_edge(s_aclk) then
            if s_aresetn = '0' then
                wr_ptr <= 0;
                rd_ptr <= 0;
                count  <= 0;
            else
                write_en := (s_axis_tvalid = '1' and full = '0');
                read_en  := (m_axis_tready = '1' and empty = '0');

                if write_en and not read_en then
                    data_mem(wr_ptr) <= s_axis_tdata;
                    keep_mem(wr_ptr) <= s_axis_tkeep;
                    last_mem(wr_ptr) <= s_axis_tlast;
                    wr_ptr <= (wr_ptr + 1) mod DEPTH;
                    count  <= count + 1;
                elsif read_en and not write_en then
                    rd_ptr <= (rd_ptr + 1) mod DEPTH;
                    count  <= count - 1;
                elsif write_en and read_en then
                    data_mem(wr_ptr) <= s_axis_tdata;
                    keep_mem(wr_ptr) <= s_axis_tkeep;
                    last_mem(wr_ptr) <= s_axis_tlast;
                    wr_ptr <= (wr_ptr + 1) mod DEPTH;
                    rd_ptr <= (rd_ptr + 1) mod DEPTH;
                end if;
            end if;
        end if;
    end process;

end Behavioral;
