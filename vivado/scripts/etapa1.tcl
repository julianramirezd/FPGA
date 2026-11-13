# ==============================================================================
# Script de automatización para Vivado 2022.2 - Etapa 1: RTL Puro
# Target: Arty Z7-20 (Digilent) - part xc7z020clg400-1
# Nivel de verificación: SOLO GENERADO (Sigue la guía del laboratorio; no probado en Vivado)
# Ejecutar en Vivado Tcl: vivado -mode batch -source vivado/scripts/etapa1.tcl
# ==============================================================================

set proj_name "lab_fsm_etapa1"
set proj_dir  "./vivado/build_etapa1"
set part_name "xc7z020clg400-1"
set board_part "digilentinc.com:arty-z7-20:part0:*"

puts "==> [ETAPA 1] Creando proyecto RTL para Arty Z7-20 ($part_name)..."
create_project -force $proj_name $proj_dir -part $part_name
# El board_part es opcional: el RTL y el XDC no dependen de los board files.
# El comodin resuelve la version instalada (1.1 en Digilent/vivado-boards actual).
set board_part_matches [get_board_parts -quiet $board_part]
if {[llength $board_part_matches] > 0} {
    set board_part [lindex $board_part_matches end]
    puts "==> [ETAPA 1] board_part aplicado: $board_part"
    set_property board_part $board_part [current_project]
} else {
    puts "AVISO: board_part '$board_part' no instalado; se continua solo con la parte $part_name."
}

# Configurar lenguaje de destino y simulador
set_property target_language VHDL [current_project]

# Añadir archivos fuente VHDL
puts "==> [ETAPA 1] Añadiendo fuentes VHDL..."
add_files -norecurse {
    ./vivado/src/tick_generator.vhd
    ./vivado/src/fsm_controller.vhd
    ./vivado/src/stream_transform.vhd
    ./vivado/src/top_leds.vhd
}

# Añadir archivo de restricciones XDC
puts "==> [ETAPA 1] Añadiendo archivo de restricciones arty_z7_20_c.xdc..."
add_files -fileset constrs_1 -norecurse ./vivado/constraints/arty_z7_20_c.xdc

# Definir top_leds como módulo superior
set_property top top_leds [current_fileset]
update_compile_order -fileset sources_1

# Comprobación de sintaxis (check_syntax)
puts "==> [ETAPA 1] Comprobando sintaxis VHDL con check_syntax..."
set vhdl_files [get_files -filter {FILE_TYPE == "VHDL"}]
check_syntax -filesets sources_1

# Síntesis
puts "==> [ETAPA 1] Iniciando síntesis de top_leds..."
synth_design -top top_leds -part $part_name
write_checkpoint -force $proj_dir/post_synth.dcp

# Implementación
puts "==> [ETAPA 1] Ejecutando opt_design, place_design y route_design..."
opt_design
place_design
route_design
write_checkpoint -force $proj_dir/post_route.dcp

# Reportes de timing y utilización
report_timing_summary -file $proj_dir/timing_summary.rpt
report_utilization -file $proj_dir/utilization.rpt

# Generación de bitstream
puts "==> [ETAPA 1] Generando bitstream top_leds.bit..."
write_bitstream -force $proj_dir/top_leds.bit

puts "==> [ETAPA 1] Bitstream generado exitosamente en $proj_dir/top_leds.bit"
