# ==============================================================================
# Script de automatización para Vivado 2022.2 - Etapa 2: Empaquetado de IP AXI-Lite
# Nivel de verificación: SOLO GENERADO (Sigue la guía del laboratorio; no probado en Vivado)
# Ejecutar en Vivado Tcl: vivado -mode batch -source vivado/scripts/package_ip.tcl
# ==============================================================================

set ip_name    "RegisterControl_leds"
set ip_version "1.0"
set ip_vendor  "xilinx.com"
set ip_library "user"
set ip_dir     "./vivado/ip_repo/RegisterControl_leds_1_0"

puts "==> [ETAPA 2] Iniciando empaquetado del IP $ip_vendor:$ip_library:$ip_name:$ip_version..."

# Crear proyecto temporal para empaquetado de IP
create_project -force ip_packager_temp ./vivado/ip_packager_temp -part xc7z020clg400-1
set_property target_language VHDL [current_project]

# Añadir fuentes HDL del IP
add_files -norecurse {
    ./vivado/ip_repo/RegisterControl_leds_1_0/hdl/RegisterControl_leds_v1_0_S00_AXI.vhd
    ./vivado/ip_repo/RegisterControl_leds_1_0/hdl/RegisterControl_leds_v1_0.vhd
}
update_compile_order -fileset sources_1

# Iniciar empaquetado de IP desde la carpeta de fuentes
ipx::package_project -root_dir $ip_dir -vendor $ip_vendor -library $ip_library -taxonomy /UserIP -import_files

# Configurar propiedades del componente IP
set core [ipx::current_core]
set_property name $ip_name $core
set_property version $ip_version $core
set_property display_name "RegisterControl_leds_v1_0" $core
set_property description "AXI4-Lite Slave Peripheral for FSM Mode/Value and RGB LED color/period control" $core

# Inferencia automática de interfaces de bus (S00_AXI, aclk, aresetn)
ipx::infer_bus_interfaces xilinx.com:interface:aximm_rtl:1.0 $core
ipx::infer_bus_interfaces xilinx.com:signal:clock_rtl:1.0 $core
ipx::infer_bus_interfaces xilinx.com:signal:reset_rtl:1.0 $core

# Actualizar checksums y guardar componente
ipx::update_checksums $core
ipx::save_core $core

puts "==> [ETAPA 2] IP empaquetado exitosamente en $ip_dir como $ip_vendor:$ip_library:$ip_name:$ip_version"
