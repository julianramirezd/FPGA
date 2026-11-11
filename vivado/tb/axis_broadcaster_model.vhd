----------------------------------------------------------------------------------
-- Behavioral Model of AXI4-Stream Broadcaster (1-to-2)
-- NOTE: Modelo de comportamiento para simulación GHDL, NO es el IP cerrado de Xilinx.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity axis_broadcaster_model is
    generic (
        DATA_WIDTH : positive := 32
    );
    port (
        aclk    : in  std_logic;
        aresetn : in  std_logic;

        -- Slave stream
        s_axis_tdata  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        s_axis_tkeep  : in  std_logic_vector((DATA_WIDTH/8)-1 downto 0);
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic;
        s_axis_tlast  : in  std_logic;

        -- Master 00 stream (to stream_transform)
        m00_axis_tdata  : out std_logic_vector(DATA_WIDTH-1 downto 0);
        m00_axis_tkeep  : out std_logic_vector((DATA_WIDTH/8)-1 downto 0);
        m00_axis_tvalid : out std_logic;
        m00_axis_tready : in  std_logic;
        m00_axis_tlast  : out std_logic;

        -- Master 01 stream (to FIFO1 -> FSM)
        m01_axis_tdata  : out std_logic_vector(DATA_WIDTH-1 downto 0);
        m01_axis_tkeep  : out std_logic_vector((DATA_WIDTH/8)-1 downto 0);
        m01_axis_tvalid : out std_logic;
        m01_axis_tready : in  std_logic;
        m01_axis_tlast  : out std_logic
    );
end axis_broadcaster_model;

architecture Behavioral of axis_broadcaster_model is
    signal pending0 : std_logic := '0';
    signal pending1 : std_logic := '0';
begin

    -- Pass data directly to both ports
    m00_axis_tdata <= s_axis_tdata;
    m00_axis_tkeep <= s_axis_tkeep;
    m00_axis_tlast <= s_axis_tlast;

    m01_axis_tdata <= s_axis_tdata;
    m01_axis_tkeep <= s_axis_tkeep;
    m01_axis_tlast <= s_axis_tlast;

    -- Valid is high on output if slave valid is high and that output hasn't already accepted this beat
    m00_axis_tvalid <= s_axis_tvalid and (not pending0);
    m01_axis_tvalid <= s_axis_tvalid and (not pending1);

    -- Slave ready when both outputs are ready or already completed
    s_axis_tready <= s_axis_tvalid and 
                     (m00_axis_tready or pending0) and 
                     (m01_axis_tready or pending1);

    process (aclk)
        variable ack0 : boolean;
        variable ack1 : boolean;
        variable transfer_done : boolean;
    begin
        if rising_edge(aclk) then
            if aresetn = '0' then
                pending0 <= '0';
                pending1 <= '0';
            else
                if s_axis_tvalid = '1' then
                    ack0 := (m00_axis_tready = '1' or pending0 = '1');
                    ack1 := (m01_axis_tready = '1' or pending1 = '1');
                    transfer_done := (ack0 and ack1);

                    if transfer_done then
                        pending0 <= '0';
                        pending1 <= '0';
                    else
                        if m00_axis_tready = '1' then
                            pending0 <= '1';
                        end if;
                        if m01_axis_tready = '1' then
                            pending1 <= '1';
                        end if;
                    end if;
                else
                    pending0 <= '0';
                    pending1 <= '0';
                end if;
            end if;
        end if;
    end process;

end Behavioral;
