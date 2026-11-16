#!/usr/bin/env python3
"""
Generador de script Tcl para el Block Design de Vivado 2022.2 (build_bd.tcl)
Genera el diseño completo 'hardware' a partir de la especificación vivado/spec/bd_spec.json.

Nivel de verificación del Tcl generado: SOLO GENERADO
"""

import json
import sys
import os

def generate_tcl(spec_path, output_tcl_path):
    with open(spec_path, 'r', encoding='utf-8') as f:
        spec = json.load(f)

    lines = []
    lines.append("# ==============================================================================")
    lines.append("# Script de generación de Block Design para Vivado 2022.2 - Etapa 3")
    lines.append("# Nivel de verificación: SOLO GENERADO (Sigue fielmente la guía del estudiante)")
    lines.append("# Ejecutar en Vivado Tcl: vivado -mode batch -source vivado/scripts/build_bd.tcl")
    lines.append("# ==============================================================================\n")

    board_display = spec.get("board_display_name", "Arty Z7-20")
    lines.append(f"set proj_name \"{spec.get('project_name', 'lab_fsm_hardware')}\"")
    lines.append(f"set proj_dir  \"{spec.get('project_dir', './vivado/build_hardware')}\"")
    lines.append(f"set part_name \"{spec.get('target_part', 'xc7z020clg400-1')}\"")
    lines.append(f"set board_part \"{spec.get('board_part', 'digilentinc.com:arty-z7-20:part0:*')}\"\n")

    lines.append(f"puts \"==> ETAPA 3: Creando proyecto $proj_name para {board_display}...\"")
    lines.append("create_project -force $proj_name $proj_dir -part $part_name")
    lines.append("# El board_part solo se aplica si los board files de Digilent estan instalados.")
    lines.append("# El PS7 se configura explicitamente mas abajo, asi que el diseno no depende de ellos.")
    lines.append("# Se usa un comodin porque la version del board file cambia entre instalaciones")
    lines.append("# (p. ej. 1.1 en Digilent/vivado-boards actual; 1.0 en copias antiguas).")
    lines.append("set board_part_matches [get_board_parts -quiet $board_part]")
    lines.append("if {[llength $board_part_matches] > 0} {")
    lines.append("    set board_part [lindex $board_part_matches end]")
    lines.append("    puts \"==> board_part aplicado: $board_part\"")
    lines.append("    set_property board_part $board_part [current_project]")
    lines.append("} else {")
    lines.append(f"    puts \"AVISO: board_part '$board_part' no instalado; se continua solo con la parte $part_name.\"")
    lines.append("}")
    lines.append("set_property target_language VHDL [current_project]\n")

    lines.append("# Configurar repositorio de IPs propios")
    for repo in spec.get("ip_repo_paths", []):
        lines.append(f"set_property ip_repo_paths [concat [get_property ip_repo_paths [current_project]] \"{repo}\"] [current_project]")
    lines.append("update_ip_catalog\n")

    lines.append("# Añadir fuentes RTL para módulos Add Module (VHDL)")
    lines.append("add_files -norecurse {")
    lines.append("    ./vivado/src/tick_generator.vhd")
    lines.append("    ./vivado/src/fsm_controller.vhd")
    lines.append("    ./vivado/src/stream_transform.vhd")
    lines.append("    ./vivado/src/rgb_led_controller.vhd")
    lines.append("}")
    lines.append("update_compile_order -fileset sources_1\n")

    lines.append("# Añadir restricciones XDC para etapa 3 (Block Design)")
    lines.append(f"add_files -fileset constrs_1 -norecurse {spec.get('constraints_file', './vivado/constraints/arty_z7_20_bd.xdc')}\n")

    lines.append(f"# Crear Block Design '{spec['design_name']}'")
    lines.append(f"create_bd_design \"{spec['design_name']}\"")
    lines.append(f"current_bd_design \"{spec['design_name']}\"\n")

    lines.append("# 1. Instanciación y parametrización de bloques")
    for block_name, block_info in spec.get("blocks", {}).items():
        if "vlnv" in block_info:
            lines.append(f"puts \"==> Creando celda IP {block_name} ({block_info['vlnv']})...\"")
            lines.append(f"create_bd_cell -type ip -vlnv {block_info['vlnv']} {block_name}")
            if block_name == "processing_system7_0":
                # Configuración explícita del PS7 (orden validado en Vivado 2022.2).
                # La Arty Z7-20 usa el mismo SoC xc7z020clg400-1 que la PYNQ-Z2, el
                # mismo DDR3 MT41J256M16 RE-125 y el mismo UART0 en MIO 14/15, por lo
                # que la configuración del laboratorio es directamente portable.
                # Se fija la ventana de DDR en 0x00000000-0x1FFFFFFF para que un
                # board preset de Arty no desplace el mapa de direcciones.
                for k, v in spec.get("ps_parameters", []):
                    lines.append(f"set_property CONFIG.{k} {{{v}}} [get_bd_cells processing_system7_0]")
                lines.append("make_bd_pins_external [get_bd_pins processing_system7_0/DDR]")
                lines.append("make_bd_pins_external [get_bd_pins processing_system7_0/FIXED_IO]")
        elif "module_ref" in block_info:
            lines.append(f"puts \"==> Creando celda de módulo RTL {block_name} ({block_info['module_ref']})...\"")
            lines.append(f"create_bd_cell -type module -reference {block_info['module_ref']} {block_name}")
        
        params = block_info.get("parameters", {})
        if params:
            param_list = " ".join([f"CONFIG.{k} {{{v}}}" for k, v in params.items()])
            lines.append(f"set_property -dict [list {param_list}] [get_bd_cells {block_name}]")
        lines.append("")

    lines.append("# 2. Creación de puertos externos")
    for port_name, port_info in spec.get("external_ports", {}).items():
        direction = port_info.get("direction", "O")
        if "left" in port_info and "right" in port_info:
            lines.append(f"create_bd_port -dir {direction} -from {port_info['left']} -to {port_info['right']} {port_name}")
        else:
            lines.append(f"create_bd_port -dir {direction} {port_name}")
    lines.append("")

    lines.append("# 3. Conexiones de interfaces AXI / AXI-Stream")
    for conn in spec.get("interface_connections", []):
        lines.append(f"connect_bd_intf_net [get_bd_intf_pins {conn['from']}] [get_bd_intf_pins {conn['to']}]")
    lines.append("")

    lines.append("# 4. Conexiones de señales discretas (Nets)")
    for net in spec.get("net_connections", []):
        dest_pins = []
        for dst in net["to"]:
            if dst in spec.get("external_ports", {}):
                dest_pins.append(f"[get_bd_ports {dst}]")
            else:
                dest_pins.append(f"[get_bd_pins {dst}]")
        dest_str = " ".join(dest_pins)
        lines.append(f"connect_bd_net [get_bd_pins {net['from']}] {dest_str}")
    lines.append("")

    lines.append("# 5. Redes de Reloj y Reset")
    lines.append("# Fuente de reloj PS FCLK_CLK0 (100 MHz)")
    clk_pins = [
        "processing_system7_0/M_AXI_GP0_ACLK",
        "processing_system7_0/S_AXI_GP0_ACLK",
        "ps7_0_axi_periph/ACLK",
        "ps7_0_axi_periph/S00_ACLK",
        "ps7_0_axi_periph/M00_ACLK",
        "ps7_0_axi_periph/M01_ACLK",
        "ps7_0_axi_periph/M02_ACLK",
        "axi_mem_intercon/ACLK",
        "axi_mem_intercon/S00_ACLK",
        "axi_mem_intercon/S01_ACLK",
        "axi_mem_intercon/M00_ACLK",
        "rst_ps7_0_100M/slowest_sync_clk",
        "RegisterControl_leds_0/s00_axi_aclk",
        "axi_dma_reception/s_axi_lite_aclk",
        "axi_dma_reception/m_axi_mm2s_aclk",
        "axi_dma_transmission/s_axi_lite_aclk",
        "axi_dma_transmission/m_axi_s2mm_aclk",
        "fifo_generator_0/s_aclk",
        "axis_broadcaster_0/aclk",
        "stream_transform_0/aclk",
        "fifo_generator_1/s_aclk",
        "fsm_controller_0/clk",
        "tick_generator_0/clk",
        "rgb_led_controller_0/clk"
    ]
    clk_pins_str = " ".join([f"[get_bd_pins {p}]" for p in clk_pins])
    lines.append(f"connect_bd_net [get_bd_pins {spec['clock']['source']}] {clk_pins_str}\n")

    lines.append("# Conexión Reset Crudo: FCLK_RESET0_N -> rst_ps7_0_100M/ext_reset_in")
    lines.append(f"connect_bd_net [get_bd_pins {spec['reset']['source_raw']}] [get_bd_pins {spec['reset']['controller']}/ext_reset_in]\n")

    lines.append("# Reset de interconexión AXI (interconnect_aresetn)")
    lines.append("connect_bd_net [get_bd_pins rst_ps7_0_100M/interconnect_aresetn] [get_bd_pins ps7_0_axi_periph/ARESETN] [get_bd_pins axi_mem_intercon/ARESETN]\n")

    lines.append("# Reset de periféricos (peripheral_aresetn)")
    rst_pins = [
        "ps7_0_axi_periph/S00_ARESETN",
        "ps7_0_axi_periph/M00_ARESETN",
        "ps7_0_axi_periph/M01_ARESETN",
        "ps7_0_axi_periph/M02_ARESETN",
        "axi_mem_intercon/S00_ARESETN",
        "axi_mem_intercon/S01_ARESETN",
        "axi_mem_intercon/M00_ARESETN",
        "RegisterControl_leds_0/s00_axi_aresetn",
        "axi_dma_reception/axi_resetn",
        "axi_dma_transmission/axi_resetn",
        "fifo_generator_0/s_aresetn",
        "axis_broadcaster_0/aresetn",
        "stream_transform_0/aresetn",
        "fifo_generator_1/s_aresetn",
        "fsm_controller_0/rst",
        "tick_generator_0/rst",
        "rgb_led_controller_0/rst"
    ]
    rst_pins_str = " ".join([f"[get_bd_pins {p}]" for p in rst_pins])
    lines.append(f"connect_bd_net [get_bd_pins {spec['reset']['peripheral_aresetn']}] {rst_pins_str}\n")

    lines.append("# 6. Asignación del Mapa de Direcciones (Address Editor)")
    lines.append("#    Con esta configuración del PS7, el asignador de Vivado coloca los")
    lines.append("#    periféricos exactamente en los rangos de la guía")
    lines.append("#    (verificado empíricamente; ver docs HALLAZGOS_GUIA §12):")
    lines.append("#    0x00000000  DMA MM2S/S2MM (DDR, 512M), 0x43C00000 RegisterControl_leds (64K),")
    lines.append("#    0x40400000 DMA reception (64K), 0x40410000 DMA transmission (64K).")
    lines.append("assign_bd_address")
    lines.append("")

    lines.append("# 7. Validación del diseño de bloques")
    lines.append("puts \"==> ETAPA 3: Validando Block Design (validate_bd_design)...\"")
    lines.append("validate_bd_design")
    lines.append("save_bd_design\n")

    lines.append("# 8. Creación del Wrapper HDL")
    lines.append(f"set bd_file [get_files {spec['design_name']}.bd]")
    lines.append(f"set wrapper_file [make_wrapper -files $bd_file -top]")
    lines.append("add_files -norecurse $wrapper_file")
    lines.append("update_compile_order -fileset sources_1\n")

    lines.append("# 9. Síntesis, Implementación y Generación de Bitstream")
    lines.append("puts \"==> ETAPA 3: Lanzando síntesis e implementación hasta bitstream...\"")
    lines.append("launch_runs impl_1 -to_step write_bitstream -jobs 4")
    lines.append("wait_on_run impl_1\n")

    xsa_file = spec.get("xsa_file", "hardware_wrapper.xsa")
    lines.append(f"# 10. Exportar Plataforma de Hardware ({xsa_file})")
    lines.append(f"puts \"==> ETAPA 3: Exportando {xsa_file} con bitstream incluido...\"")
    lines.append(f"write_hw_platform -fixed -include_bit -force -file {xsa_file}")
    lines.append("puts \"==> ETAPA 3: Block design y hardware_wrapper.xsa completados exitosamente.\"\n")

    with open(output_tcl_path, 'w', encoding='utf-8') as f:
        f.write("\n".join(lines))

    print(f"[OK] Script Tcl generado exitosamente: {output_tcl_path}")

if __name__ == "__main__":
    spec = "vivado/spec/bd_spec.json"
    out  = "vivado/scripts/build_bd.tcl"
    if len(sys.argv) > 1:
        spec = sys.argv[1]
    if len(sys.argv) > 2:
        out = sys.argv[2]
    generate_tcl(spec, out)
