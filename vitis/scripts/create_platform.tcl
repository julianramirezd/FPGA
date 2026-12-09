# ==============================================================================
# Script de automatización para Vitis 2022.2 (XSCT) - Creación de Plataforma
# Target: Arty Z7-20 (Digilent) - PS7 Cortex-A9, UART0 (MIO 14/15) a 115200
# Nivel de verificación: EJECUTADO (Vitis 2022.2 real, XSA de la Arty Z7-20)
# Ejecutar en terminal: xsct vitis/scripts/create_platform.tcl
#
# La plataforma se genera desde el hardware_wrapper.xsa exportado por Vivado
# (Fase 2). La Arty Z7-20 usa el mismo PS7 y el mismo UART0 que la PYNQ-Z2,
# por lo que los nombres ps7_cortexa9_0 / ps7_uart_0 no cambian.
# ==============================================================================

set ws_dir       "./vitis/workspace"
set xsa_file     "hardware_wrapper.xsa"
set plat_name    "hardware_platform"
set proc_core    "ps7_cortexa9_0"

puts "==> ETAPA 3/VITIS: Configurando workspace en $ws_dir..."
setws $ws_dir

# El script debe poder reejecutarse: elimina apps y plataforma previas.
foreach app_name {main_baremetal main_freertos} {
    catch {app remove $app_name}
}
catch {
    platform remove $plat_name
    puts "==> ETAPA 3/VITIS: plataforma previa '$plat_name' eliminada."
}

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
