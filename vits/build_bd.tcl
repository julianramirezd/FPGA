# ==============================================================================
# Script de generación de Block Design para Vivado 2022.2 - Etapa 3
# Nivel de verificación: SOLO GENERADO (Sigue fielmente la guía del estudiante)
# Ejecutar en Vivado Tcl: vivado -mode batch -source vivado/scripts/build_bd.tcl
# ==============================================================================

set proj_name "lab_fsm_hardware"
set proj_dir  "./vivado/build_hardware"
set part_name "xc7z020clg400-1"
set board_part "digilentinc.com:arty-z7-20:part0:*"

puts "==> ETAPA 3: Creando proyecto $proj_name para Arty Z7-20..."
create_project -force $proj_name $proj_dir -part $part_name
# El board_part solo se aplica si los board files de Digilent estan instalados.
# El PS7 se configura explicitamente mas abajo, asi que el diseno no depende de ellos.
# Se usa un comodin porque la version del board file cambia entre instalaciones
# (p. ej. 1.1 en Digilent/vivado-boards actual; 1.0 en copias antiguas).
set board_part_matches [get_board_parts -quiet $board_part]
if {[llength $board_part_matches] > 0} {
    set board_part [lindex $board_part_matches end]
    puts "==> board_part aplicado: $board_part"
    set_property board_part $board_part [current_project]
} else {
    puts "AVISO: board_part '$board_part' no instalado; se continua solo con la parte $part_name."
}
set_property target_language VHDL [current_project]

# Configurar repositorio de IPs propios
set_property ip_repo_paths [concat [get_property ip_repo_paths [current_project]] "./vivado/ip_repo"] [current_project]
update_ip_catalog

# Añadir fuentes RTL para módulos Add Module (VHDL)
add_files -norecurse {
    ./vivado/src/tick_generator.vhd
    ./vivado/src/fsm_controller.vhd
    ./vivado/src/stream_transform.vhd
    ./vivado/src/rgb_led_controller.vhd
}
update_compile_order -fileset sources_1

# Añadir restricciones XDC para etapa 3 (Block Design)
add_files -fileset constrs_1 -norecurse ./vivado/constraints/arty_z7_20_bd.xdc

# Crear Block Design 'hardware'
create_bd_design "hardware"
current_bd_design "hardware"

# 1. Instanciación y parametrización de bloques
puts "==> Creando celda IP processing_system7_0 (xilinx.com:ip:processing_system7:5.5)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 processing_system7_0
set_property CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {50} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_ARMPLL_CTRL_FBDIV {26} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_IOPLL_CTRL_FBDIV {20} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_DDRPLL_CTRL_FBDIV {26} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ {100.000000} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_FCLK0_PERIPHERAL_CLKSRC {IO PLL} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_FCLK0_PERIPHERAL_DIVISOR0 {5} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_FCLK0_PERIPHERAL_DIVISOR1 {2} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_FPGA_FCLK0_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_FPGA1_PERIPHERAL_FREQMHZ {50} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_USE_M_AXI_GP0 {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_USE_S_AXI_GP0 {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_USE_CR_FABRIC {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART0_UART0_IO {MIO 14 .. 15} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART0_BAUD_RATE {115200} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART_PERIPHERAL_CLKSRC {IO PLL} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART_PERIPHERAL_DIVISOR0 {10} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART_PERIPHERAL_FREQMHZ {100} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UART_PERIPHERAL_VALID {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_EN_SDIO0 {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SD0_PERIPHERAL_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SD0_SD0_IO {MIO 40 .. 45} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SDIO_PERIPHERAL_CLKSRC {IO PLL} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SDIO_PERIPHERAL_DIVISOR0 {20} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SDIO_PERIPHERAL_FREQMHZ {50} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SDIO_PERIPHERAL_VALID {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SD0_GRP_CD_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_SD0_GRP_CD_IO {MIO 47} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_PERIPHERAL_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_QSPI_IO {MIO 1 .. 6} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_GRP_SINGLE_SS_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_GRP_SINGLE_SS_IO {MIO 1 .. 6} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_GRP_FBCLK_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_GRP_FBCLK_IO {MIO 8} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_PERIPHERAL_FREQMHZ {200} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_PERIPHERAL_DIVISOR0 {5} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_QSPI_INTERNAL_HIGHADDRESS {0xFCFFFFFF} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_EN_QSPI {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_EN_UART0 {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_EN_GPIO {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_EN_DDR {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_GPIO_MIO_GPIO_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_GPIO_MIO_GPIO_IO {MIO} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_GPIO_PERIPHERAL_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_PRESET_BANK0_VOLTAGE {LVCMOS 3.3V} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 1.8V} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_MIO_PRIMITIVE {54} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_MIO_TREE_PERIPHERALS {GPIO#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#Quad SPI Flash#GPIO#Quad SPI Flash#GPIO#GPIO#GPIO#GPIO#GPIO#UART 0#UART 0#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO#SD 0#SD 0#SD 0#SD 0#SD 0#SD 0#GPIO#SD 0#GPIO#GPIO#GPIO#GPIO#GPIO#GPIO} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_MIO_TREE_SIGNALS {gpio[0]#qspi0_ss_b#qspi0_io[0]#qspi0_io[1]#qspi0_io[2]#qspi0_io[3]/HOLD_B#qspi0_sclk#gpio[7]#qspi_fbclk#gpio[9]#gpio[10]#gpio[11]#gpio[12]#gpio[13]#rx#tx#gpio[16]#gpio[17]#gpio[18]#gpio[19]#gpio[20]#gpio[21]#gpio[22]#gpio[23]#gpio[24]#gpio[25]#gpio[26]#gpio[27]#gpio[28]#gpio[29]#gpio[30]#gpio[31]#gpio[32]#gpio[33]#gpio[34]#gpio[35]#gpio[36]#gpio[37]#gpio[38]#gpio[39]#clk#cmd#data[0]#data[1]#data[2]#data[3]#gpio[46]#cd#gpio[48]#gpio[49]#gpio[50]#gpio[51]#gpio[52]#gpio[53]} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_ENABLE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_MEMORY_TYPE {DDR 3} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_FREQ_MHZ {525} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41J256M16 RE-125} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_SPEED_BIN {DDR3_1066F} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DEVICE_CAPACITY {4096 MBits} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DRAM_WIDTH {16 Bits} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BANK_ADDR_COUNT {3} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_ROW_ADDR_COUNT {15} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_COL_ADDR_COUNT {10} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_CL {7} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_CWL {6} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_T_RCD {7} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_T_RP {7} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_T_RC {48.91} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_T_RAS_MIN {35.0} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_T_FAW {40.0} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_AL {0} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BL {8} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_ECC {Disabled} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_HIGH_TEMP {Normal (0-85)} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_TRAIN_WRITE_LEVEL {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_TRAIN_READ_GATE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_TRAIN_DATA_EYE {1} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_TO_CLK_DELAY_0 {0.040} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_TO_CLK_DELAY_1 {0.058} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BOARD_DELAY0 {0.223} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BOARD_DELAY1 {0.212} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BOARD_DELAY2 {0.085} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_BOARD_DELAY3 {0.092} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_0_PACKAGE_LENGTH {105.056} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_1_PACKAGE_LENGTH {66.904} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_0_PROPOGATION_DELAY {160} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_1_PROPOGATION_DELAY {160} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_PACKAGE_DDR_BOARD_DELAY0 {0.223} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_PACKAGE_DDR_BOARD_DELAY1 {0.212} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_CLOCK_0_LENGTH_MM {25.8} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQ_0_LENGTH_MM {16.5} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_0_LENGTH_MM {15.6} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQS_1_LENGTH_MM {18.8} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_DQ_1_LENGTH_MM {18} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_ADV_ENABLE {0} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_CLOCK_STOP_EN {0} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_UIPARAM_DDR_USE_INTERNAL_VREF {0} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_DDR_RAM_BASEADDR {0x00000000} [get_bd_cells processing_system7_0]
set_property CONFIG.PCW_DDR_RAM_HIGHADDR {0x1FFFFFFF} [get_bd_cells processing_system7_0]
make_bd_pins_external [get_bd_pins processing_system7_0/DDR]
make_bd_pins_external [get_bd_pins processing_system7_0/FIXED_IO]

puts "==> Creando celda IP rst_ps7_0_100M (xilinx.com:ip:proc_sys_reset:5.0)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_ps7_0_100M

puts "==> Creando celda IP ps7_0_axi_periph (xilinx.com:ip:axi_interconnect:2.1)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 ps7_0_axi_periph
set_property -dict [list CONFIG.NUM_SI {1} CONFIG.NUM_MI {3}] [get_bd_cells ps7_0_axi_periph]

puts "==> Creando celda IP axi_mem_intercon (xilinx.com:ip:axi_interconnect:2.1)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 axi_mem_intercon
set_property -dict [list CONFIG.NUM_SI {2} CONFIG.NUM_MI {1}] [get_bd_cells axi_mem_intercon]

puts "==> Creando celda IP RegisterControl_leds_0 (xilinx.com:user:RegisterControl_leds:1.0)..."
create_bd_cell -type ip -vlnv xilinx.com:user:RegisterControl_leds:1.0 RegisterControl_leds_0

puts "==> Creando celda IP axi_dma_reception (xilinx.com:ip:axi_dma:7.1)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dma:7.1 axi_dma_reception
set_property -dict [list CONFIG.c_include_sg {0} CONFIG.c_include_s2mm {0} CONFIG.c_include_mm2s {1} CONFIG.c_sg_length_width {8}] [get_bd_cells axi_dma_reception]

puts "==> Creando celda IP axi_dma_transmission (xilinx.com:ip:axi_dma:7.1)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dma:7.1 axi_dma_transmission
set_property -dict [list CONFIG.c_include_sg {0} CONFIG.c_include_mm2s {0} CONFIG.c_include_s2mm {1} CONFIG.c_sg_length_width {8}] [get_bd_cells axi_dma_transmission]

puts "==> Creando celda IP fifo_generator_0 (xilinx.com:ip:fifo_generator:13.2)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:fifo_generator:13.2 fifo_generator_0
set_property -dict [list CONFIG.INTERFACE_TYPE {AXI_STREAM} CONFIG.Clock_Type_AXI {Common_Clock} CONFIG.TDATA_NUM_BYTES {4} CONFIG.TUSER_WIDTH {0} CONFIG.Input_Depth_axis {16} CONFIG.HAS_TKEEP {true} CONFIG.Enable_TLAST {true}] [get_bd_cells fifo_generator_0]

puts "==> Creando celda IP fifo_generator_1 (xilinx.com:ip:fifo_generator:13.2)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:fifo_generator:13.2 fifo_generator_1
set_property -dict [list CONFIG.INTERFACE_TYPE {AXI_STREAM} CONFIG.Clock_Type_AXI {Common_Clock} CONFIG.TDATA_NUM_BYTES {4} CONFIG.TUSER_WIDTH {0} CONFIG.Input_Depth_axis {16} CONFIG.HAS_TKEEP {true} CONFIG.Enable_TLAST {true}] [get_bd_cells fifo_generator_1]

puts "==> Creando celda IP axis_broadcaster_0 (xilinx.com:ip:axis_broadcaster:1.1)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:axis_broadcaster:1.1 axis_broadcaster_0
set_property -dict [list CONFIG.NUM_MI {2}] [get_bd_cells axis_broadcaster_0]

puts "==> Creando celda de módulo RTL stream_transform_0 (stream_transform)..."
create_bd_cell -type module -reference stream_transform stream_transform_0

puts "==> Creando celda de módulo RTL fsm_controller_0 (fsm_controller)..."
create_bd_cell -type module -reference fsm_controller fsm_controller_0

puts "==> Creando celda de módulo RTL tick_generator_0 (tick_generator)..."
create_bd_cell -type module -reference tick_generator tick_generator_0
set_property -dict [list CONFIG.CLK_FREQ_HZ {100000000} CONFIG.HALF_PERIOD_MS {125}] [get_bd_cells tick_generator_0]

puts "==> Creando celda de módulo RTL rgb_led_controller_0 (rgb_led_controller)..."
create_bd_cell -type module -reference rgb_led_controller rgb_led_controller_0
set_property -dict [list CONFIG.CLK_FREQ_HZ {100000000} CONFIG.MAX_PERIOD_MS {40000}] [get_bd_cells rgb_led_controller_0]

# 2. Creación de puertos externos
create_bd_port -dir O -from 3 -to 0 led
create_bd_port -dir O -from 2 -to 0 rgb_led4
create_bd_port -dir O -from 2 -to 0 rgb_led5

# 3. Conexiones de interfaces AXI / AXI-Stream
connect_bd_intf_net [get_bd_intf_pins processing_system7_0/M_AXI_GP0] [get_bd_intf_pins ps7_0_axi_periph/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins ps7_0_axi_periph/M00_AXI] [get_bd_intf_pins RegisterControl_leds_0/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins ps7_0_axi_periph/M01_AXI] [get_bd_intf_pins axi_dma_reception/S_AXI_LITE]
connect_bd_intf_net [get_bd_intf_pins ps7_0_axi_periph/M02_AXI] [get_bd_intf_pins axi_dma_transmission/S_AXI_LITE]
connect_bd_intf_net [get_bd_intf_pins axi_dma_reception/M_AXI_MM2S] [get_bd_intf_pins axi_mem_intercon/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_dma_transmission/M_AXI_S2MM] [get_bd_intf_pins axi_mem_intercon/S01_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_mem_intercon/M00_AXI] [get_bd_intf_pins processing_system7_0/S_AXI_GP0]
connect_bd_intf_net [get_bd_intf_pins axi_dma_reception/M_AXIS_MM2S] [get_bd_intf_pins fifo_generator_0/S_AXIS]
connect_bd_intf_net [get_bd_intf_pins fifo_generator_0/M_AXIS] [get_bd_intf_pins axis_broadcaster_0/S_AXIS]
connect_bd_intf_net [get_bd_intf_pins axis_broadcaster_0/M00_AXIS] [get_bd_intf_pins stream_transform_0/s_axis]
connect_bd_intf_net [get_bd_intf_pins axis_broadcaster_0/M01_AXIS] [get_bd_intf_pins fifo_generator_1/S_AXIS]
connect_bd_intf_net [get_bd_intf_pins stream_transform_0/m_axis] [get_bd_intf_pins axi_dma_transmission/S_AXIS_S2MM]
connect_bd_intf_net [get_bd_intf_pins fifo_generator_1/M_AXIS] [get_bd_intf_pins fsm_controller_0/s_axis]

# 4. Conexiones de señales discretas (Nets)
connect_bd_net [get_bd_pins RegisterControl_leds_0/mode] [get_bd_pins fsm_controller_0/mode]
connect_bd_net [get_bd_pins RegisterControl_leds_0/val] [get_bd_pins fsm_controller_0/val]
connect_bd_net [get_bd_pins tick_generator_0/tick] [get_bd_pins fsm_controller_0/tick]
connect_bd_net [get_bd_pins fsm_controller_0/leds] [get_bd_ports led]
connect_bd_net [get_bd_pins RegisterControl_leds_0/rgb_period] [get_bd_pins rgb_led_controller_0/period_ms]
connect_bd_net [get_bd_pins RegisterControl_leds_0/rgb_color] [get_bd_pins rgb_led_controller_0/color]
connect_bd_net [get_bd_pins RegisterControl_leds_0/rgb_enable] [get_bd_pins rgb_led_controller_0/enable]
connect_bd_net [get_bd_pins rgb_led_controller_0/rgb_led4] [get_bd_ports rgb_led4]
connect_bd_net [get_bd_pins rgb_led_controller_0/rgb_led5] [get_bd_ports rgb_led5]

# 5. Redes de Reloj y Reset
# Fuente de reloj PS FCLK_CLK0 (100 MHz)
connect_bd_net [get_bd_pins processing_system7_0/FCLK_CLK0] [get_bd_pins processing_system7_0/M_AXI_GP0_ACLK] [get_bd_pins processing_system7_0/S_AXI_GP0_ACLK] [get_bd_pins ps7_0_axi_periph/ACLK] [get_bd_pins ps7_0_axi_periph/S00_ACLK] [get_bd_pins ps7_0_axi_periph/M00_ACLK] [get_bd_pins ps7_0_axi_periph/M01_ACLK] [get_bd_pins ps7_0_axi_periph/M02_ACLK] [get_bd_pins axi_mem_intercon/ACLK] [get_bd_pins axi_mem_intercon/S00_ACLK] [get_bd_pins axi_mem_intercon/S01_ACLK] [get_bd_pins axi_mem_intercon/M00_ACLK] [get_bd_pins rst_ps7_0_100M/slowest_sync_clk] [get_bd_pins RegisterControl_leds_0/s00_axi_aclk] [get_bd_pins axi_dma_reception/s_axi_lite_aclk] [get_bd_pins axi_dma_reception/m_axi_mm2s_aclk] [get_bd_pins axi_dma_transmission/s_axi_lite_aclk] [get_bd_pins axi_dma_transmission/m_axi_s2mm_aclk] [get_bd_pins fifo_generator_0/s_aclk] [get_bd_pins axis_broadcaster_0/aclk] [get_bd_pins stream_transform_0/aclk] [get_bd_pins fifo_generator_1/s_aclk] [get_bd_pins fsm_controller_0/clk] [get_bd_pins tick_generator_0/clk] [get_bd_pins rgb_led_controller_0/clk]

# Conexión Reset Crudo: FCLK_RESET0_N -> rst_ps7_0_100M/ext_reset_in
connect_bd_net [get_bd_pins processing_system7_0/FCLK_RESET0_N] [get_bd_pins rst_ps7_0_100M/ext_reset_in]

# Reset de interconexión AXI (interconnect_aresetn)
connect_bd_net [get_bd_pins rst_ps7_0_100M/interconnect_aresetn] [get_bd_pins ps7_0_axi_periph/ARESETN] [get_bd_pins axi_mem_intercon/ARESETN]

# Reset de periféricos (peripheral_aresetn)
connect_bd_net [get_bd_pins rst_ps7_0_100M/peripheral_aresetn] [get_bd_pins ps7_0_axi_periph/S00_ARESETN] [get_bd_pins ps7_0_axi_periph/M00_ARESETN] [get_bd_pins ps7_0_axi_periph/M01_ARESETN] [get_bd_pins ps7_0_axi_periph/M02_ARESETN] [get_bd_pins axi_mem_intercon/S00_ARESETN] [get_bd_pins axi_mem_intercon/S01_ARESETN] [get_bd_pins axi_mem_intercon/M00_ARESETN] [get_bd_pins RegisterControl_leds_0/s00_axi_aresetn] [get_bd_pins axi_dma_reception/axi_resetn] [get_bd_pins axi_dma_transmission/axi_resetn] [get_bd_pins fifo_generator_0/s_aresetn] [get_bd_pins axis_broadcaster_0/aresetn] [get_bd_pins stream_transform_0/aresetn] [get_bd_pins fifo_generator_1/s_aresetn] [get_bd_pins fsm_controller_0/rst] [get_bd_pins tick_generator_0/rst] [get_bd_pins rgb_led_controller_0/rst]

# 6. Asignación del Mapa de Direcciones (Address Editor)
#    Mapa exigido por la guía:
#    0x00000000  DDR (512M), 0x43C00000 RegisterControl_leds (64K),
#    0x40400000 DMA reception (64K), 0x40410000 DMA transmission (64K).
#
#    OJO: assign_bd_address NO garantiza esas direcciones. En Vivado 2022.2 el
#    asignador coloca el IP de usuario (rango mínimo 4K) en el primer hueco
#    libre a partir de 0x40000000, y las apps apuntan a 0x43C00000. Por eso,
#    tras la asignación automática se fuerzan los offsets de la guía.
assign_bd_address

# Fuerza el offset/rango de un segmento del espacio de direcciones del PS.
# Se usan los nombres de segmento generados por assign_bd_address; así no se
# tocan los segmentos del lado maestro de las DMA (espacio DDR), que viven en
# la misma celda y fallarían al reubicarse.
proc force_seg_addr {seg_name offset {range 64K}} {
    set seg [get_bd_addr_segs $seg_name]
    set_property offset $offset $seg
    set_property range $range $seg
}

force_seg_addr {/processing_system7_0/Data/SEG_RegisterControl_leds_0_reg0} 0x43C00000
force_seg_addr {/processing_system7_0/Data/SEG_axi_dma_reception_Reg}      0x40400000
force_seg_addr {/processing_system7_0/Data/SEG_axi_dma_transmission_Reg}   0x40410000

# Comprobación defensiva: si el offset no quedó como pide la guía, abortar.
foreach {seg_name offset} {
    {/processing_system7_0/Data/SEG_RegisterControl_leds_0_reg0} 0x43C00000
    {/processing_system7_0/Data/SEG_axi_dma_reception_Reg}      0x40400000
    {/processing_system7_0/Data/SEG_axi_dma_transmission_Reg}   0x40410000
} {
    set seg [get_bd_addr_segs $seg_name]
    if {[expr {[get_property offset $seg] != $offset}]} {
        error "Dirección incorrecta en $seg_name: [get_property offset $seg] (esperado $offset)"
    }
    puts "==> Address Editor: $seg_name -> [get_property offset $seg] (rango [get_property range $seg])"
}

# 7. Validación del diseño de bloques
puts "==> ETAPA 3: Validando Block Design (validate_bd_design)..."
validate_bd_design
save_bd_design

# 8. Creación del Wrapper HDL
set bd_file [get_files hardware.bd]
set wrapper_file [make_wrapper -files $bd_file -top]
add_files -norecurse $wrapper_file
update_compile_order -fileset sources_1

# 9. Síntesis, Implementación y Generación de Bitstream
puts "==> ETAPA 3: Lanzando síntesis e implementación hasta bitstream..."
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

# 10. Exportar Plataforma de Hardware (hardware_wrapper.xsa)
puts "==> ETAPA 3: Exportando hardware_wrapper.xsa con bitstream incluido..."
write_hw_platform -fixed -include_bit -force -file hardware_wrapper.xsa
puts "==> ETAPA 3: Block design y hardware_wrapper.xsa completados exitosamente."
