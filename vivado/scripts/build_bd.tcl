# ==============================================================================
# Script de generación de Block Design para Vivado 2022.2 - Etapa 3
# Nivel de verificación: SOLO GENERADO (Sigue fielmente la guía del estudiante)
# Ejecutar en Vivado Tcl: vivado -mode batch -source vivado/scripts/build_bd.tcl
# ==============================================================================

set proj_name "lab_fsm_hardware"
set proj_dir  "./vivado/build_hardware"
set part_name "xc7z020clg400-1"
set board_part "www.digilentinc.com:pynq-z1:part0:1.0"

puts "==> [ETAPA 3] Creando proyecto $proj_name para PYNQ-Z1..."
create_project -force $proj_name $proj_dir -part $part_name
catch { set_property board_part $board_part [current_project] }
set_property target_language VHDL [current_project]

# Configurar repositorio de IPs propios
set_property ip_repo_paths [concat [get_property ip_repo_paths [current_project]] "./vivado/ip_repo"] [current_project]
update_ip_catalog

# Añadir fuentes RTL para módulos Add Module (VHDL)
add_files -norecurse {
    ./vivado/src/tick_generator.vhd
    ./vivado/src/fsm_controller.vhd
    ./vivado/src/stream_transform.vhd
}
update_compile_order -fileset sources_1

# Añadir restricciones XDC para etapa 3 (Block Design)
add_files -fileset constrs_1 -norecurse ./vivado/constraints/pynq_bd.xdc

# Crear Block Design 'hardware'
create_bd_design "hardware"
current_bd_design "hardware"

# 1. Instanciación y parametrización de bloques
puts "==> Creando celda IP processing_system7_0 (xilinx.com:ip:processing_system7:5.5)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 processing_system7_0
catch { apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" apply_board_preset "1"} [get_bd_cells processing_system7_0] }
set_property -dict [list CONFIG.PCW_USE_M_AXI_GP0 {1} CONFIG.PCW_USE_S_AXI_GP0 {1} CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {100}] [get_bd_cells processing_system7_0]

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
set_property -dict [list CONFIG.INTERFACE_TYPE {AXI_STREAM} CONFIG.Clock_Type_AXI {Common_Clock} CONFIG.TDATA_NUM_BYTES {4} CONFIG.Has_TLAST {true} CONFIG.Has_TKEEP {true} CONFIG.TUSER_WIDTH {0} CONFIG.Input_Depth_axis {16}] [get_bd_cells fifo_generator_0]

puts "==> Creando celda IP fifo_generator_1 (xilinx.com:ip:fifo_generator:13.2)..."
create_bd_cell -type ip -vlnv xilinx.com:ip:fifo_generator:13.2 fifo_generator_1
set_property -dict [list CONFIG.INTERFACE_TYPE {AXI_STREAM} CONFIG.Clock_Type_AXI {Common_Clock} CONFIG.TDATA_NUM_BYTES {4} CONFIG.Has_TLAST {true} CONFIG.Has_TKEEP {true} CONFIG.TUSER_WIDTH {0} CONFIG.Input_Depth_axis {16}] [get_bd_cells fifo_generator_1]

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

# 2. Creación de puertos externos
create_bd_port -dir O -from 3 -to 0 led
create_bd_port -dir O tick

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
connect_bd_net [get_bd_pins tick_generator_0/tick] [get_bd_pins fsm_controller_0/tick] [get_bd_ports tick]
connect_bd_net [get_bd_pins fsm_controller_0/leds] [get_bd_ports led]

# 5. Redes de Reloj y Reset
# Fuente de reloj PS FCLK_CLK0 (100 MHz)
connect_bd_net [get_bd_pins processing_system7_0/FCLK_CLK0] [get_bd_pins processing_system7_0/M_AXI_GP0_ACLK] [get_bd_pins processing_system7_0/S_AXI_GP0_ACLK] [get_bd_pins ps7_0_axi_periph/ACLK] [get_bd_pins ps7_0_axi_periph/S00_ACLK] [get_bd_pins ps7_0_axi_periph/M00_ACLK] [get_bd_pins ps7_0_axi_periph/M01_ACLK] [get_bd_pins ps7_0_axi_periph/M02_ACLK] [get_bd_pins axi_mem_intercon/ACLK] [get_bd_pins axi_mem_intercon/S00_ACLK] [get_bd_pins axi_mem_intercon/S01_ACLK] [get_bd_pins axi_mem_intercon/M00_ACLK] [get_bd_pins rst_ps7_0_100M/slowest_sync_clk] [get_bd_pins RegisterControl_leds_0/s00_axi_aclk] [get_bd_pins axi_dma_reception/s_axi_lite_aclk] [get_bd_pins axi_dma_reception/m_axi_mm2s_aclk] [get_bd_pins axi_dma_transmission/s_axi_lite_aclk] [get_bd_pins axi_dma_transmission/m_axi_s2mm_aclk] [get_bd_pins fifo_generator_0/s_aclk] [get_bd_pins axis_broadcaster_0/aclk] [get_bd_pins stream_transform_0/aclk] [get_bd_pins fifo_generator_1/s_aclk] [get_bd_pins fsm_controller_0/clk] [get_bd_pins tick_generator_0/clk]

# Conexión Reset Crudo: FCLK_RESET0_N -> rst_ps7_0_100M/ext_reset_in
connect_bd_net [get_bd_pins processing_system7_0/FCLK_RESET0_N] [get_bd_pins rst_ps7_0_100M/ext_reset_in]

# Reset de interconexión AXI (interconnect_aresetn)
connect_bd_net [get_bd_pins rst_ps7_0_100M/interconnect_aresetn] [get_bd_pins ps7_0_axi_periph/ARESETN] [get_bd_pins axi_mem_intercon/ARESETN]

# Reset de periféricos (peripheral_aresetn)
connect_bd_net [get_bd_pins rst_ps7_0_100M/peripheral_aresetn] [get_bd_pins ps7_0_axi_periph/S00_ARESETN] [get_bd_pins ps7_0_axi_periph/M00_ARESETN] [get_bd_pins ps7_0_axi_periph/M01_ARESETN] [get_bd_pins ps7_0_axi_periph/M02_ARESETN] [get_bd_pins axi_mem_intercon/S00_ARESETN] [get_bd_pins axi_mem_intercon/S01_ARESETN] [get_bd_pins axi_mem_intercon/M00_ARESETN] [get_bd_pins RegisterControl_leds_0/s00_axi_aresetn] [get_bd_pins axi_dma_reception/axi_resetn] [get_bd_pins axi_dma_transmission/axi_resetn] [get_bd_pins fifo_generator_0/s_aresetn] [get_bd_pins axis_broadcaster_0/aresetn] [get_bd_pins stream_transform_0/aresetn] [get_bd_pins fifo_generator_1/s_aresetn] [get_bd_pins fsm_controller_0/rst] [get_bd_pins tick_generator_0/rst]

# 6. Asignación del Mapa de Direcciones (Address Editor)
create_bd_addr_seg -range 64K -offset 0x43C00000 [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs RegisterControl_leds_0/S00_AXI/reg0] SEG_RegisterControl_leds_0_S00_AXI_reg0
create_bd_addr_seg -range 64K -offset 0x40400000 [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs axi_dma_reception/S_AXI_LITE/Reg] SEG_axi_dma_reception_S_AXI_LITE_Reg
create_bd_addr_seg -range 64K -offset 0x40410000 [get_bd_addr_spaces processing_system7_0/Data] [get_bd_addr_segs axi_dma_transmission/S_AXI_LITE/Reg] SEG_axi_dma_transmission_S_AXI_LITE_Reg
create_bd_addr_seg -range 512M -offset 0x00000000 [get_bd_addr_spaces axi_dma_reception/Data_MM2S] [get_bd_addr_segs processing_system7_0/S_AXI_GP0/GP0_DDR_LOWOCM] SEG_processing_system7_0_S_AXI_GP0_GP0_DDR_LOWOCM
create_bd_addr_seg -range 512M -offset 0x00000000 [get_bd_addr_spaces axi_dma_transmission/Data_S2MM] [get_bd_addr_segs processing_system7_0/S_AXI_GP0/GP0_DDR_LOWOCM] SEG_processing_system7_0_S_AXI_GP0_GP0_DDR_LOWOCM

# 7. Validación del diseño de bloques
puts "==> [ETAPA 3] Validando Block Design (validate_bd_design)..."
validate_bd_design
save_bd_design

# 8. Creación del Wrapper HDL
set bd_file [get_files hardware.bd]
set wrapper_file [make_wrapper -files $bd_file -top]
add_files -norecurse $wrapper_file
update_compile_order -fileset sources_1

# 9. Síntesis, Implementación y Generación de Bitstream
puts "==> [ETAPA 3] Lanzando síntesis e implementación hasta bitstream..."
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

# 10. Exportar Plataforma de Hardware (hardware_wrapper.xsa)
puts "==> [ETAPA 3] Exportando hardware_wrapper.xsa con bitstream incluido..."
write_hw_platform -fixed -include_bit -force -file hardware_wrapper.xsa
puts "==> [ETAPA 3] Block design y hardware_wrapper.xsa completados exitosamente."
