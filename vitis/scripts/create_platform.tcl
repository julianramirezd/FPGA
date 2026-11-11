# ==============================================================================
# Script de automatización para Vitis 2022.2 (XSCT) - Creación de Plataforma
# Nivel de verificación: SOLO GENERADO (Sigue la guía del laboratorio; no probado con XSCT)
# Ejecutar en terminal: xsct vitis/scripts/create_platform.tcl
# ==============================================================================

set ws_dir       "./vitis/workspace"
set xsa_file     "hardware_wrapper.xsa"
set plat_name    "hardware_platform"
set proc_core    "ps7_cortexa9_0"

puts "==> ETAPA 3/VITIS: Configurando workspace en $ws_dir..."
setws $ws_dir

puts "==> ETAPA 3/VITIS: Creando plataforma '$plat_name' desde $xsa_file..."
platform create -name $plat_name -hw $xsa_file -proc $proc_core -os standalone

# Configurar dominio standalone (bare-metal)
puts "==> ETAPA 3/VITIS: Configurando dominio standalone..."
domain active standalone_domain
bsp config stdin "ps7_uart_0"
bsp config stdout "ps7_uart_0"

# Crear y configurar dominio FreeRTOS 10
puts "==> ETAPA 3/VITIS: Creando dominio FreeRTOS (freertos10_xilinx)..."
domain create -name "freertos_domain" -os "freertos10_xilinx" -proc $proc_core
domain active "freertos_domain"

# Configurar parámetros requeridos por la guía: Tick rate a 1000 Hz y heap >= 64 KB (65536 bytes)
puts "==> ETAPA 3/VITIS: Ajustando parámetros FreeRTOS: tick_rate = 1000 Hz, total_heap_size = 65536 bytes..."
bsp config tick_rate "1000"
bsp config total_heap_size "65536"
bsp config stdin "ps7_uart_0"
bsp config stdout "ps7_uart_0"

# Guardar y compilar la plataforma
puts "==> ETAPA 3/VITIS: Guardando y compilando plataforma..."
platform write
platform generate

puts "==> ETAPA 3/VITIS: Plataforma compilada exitosamente. Lista para hospedar aplicaciones bare-metal y FreeRTOS."
