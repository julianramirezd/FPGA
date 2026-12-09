# ==============================================================================
# Script de automatización para Vitis 2022.2 (XSCT) - Aplicaciones
# Target: Arty Z7-20 (Digilent) - Cortex-A9, UART0 a 115200
# Nivel de verificación: EJECUTADO (Vitis 2022.2 real: main_baremetal.elf y
# main_freertos.elf compilados desde el XSA de la Arty Z7-20)
#
# Requiere que vitis/scripts/create_platform.tcl se haya ejecutado antes:
#   xsct vitis/scripts/create_platform.tcl
#   xsct vitis/scripts/build_apps.tcl
#
# Crea y compila:
#   main_baremetal.elf  (dominio standalone)
#   main_freertos.elf   (dominio freertos10_xilinx)
# ==============================================================================

set ws_dir    "./vitis/workspace"
set plat_name "hardware_platform"

puts "==> VITIS: Abriendo workspace $ws_dir..."
setws $ws_dir
platform active $plat_name

# El script debe poder reejecutarse: borra aplicaciones previas si existen.
foreach app_name {main_baremetal main_freertos} {
    if {[catch {app remove $app_name} msg]} {
        puts "==> VITIS: (no existia $app_name, se creara)"
    } else {
        puts "==> VITIS: eliminada aplicacion previa $app_name"
    }
}

# ------------------------------------------------------------------------------
# Bare-metal
# ------------------------------------------------------------------------------
puts "==> VITIS: Creando aplicación bare-metal..."
domain active standalone_domain
app create -name main_baremetal -platform $plat_name -domain standalone_domain \
    -template "Empty Application(C)"
importsources -name main_baremetal -path ./vitis/baremetal
app build -name main_baremetal

# ------------------------------------------------------------------------------
# FreeRTOS
# ------------------------------------------------------------------------------
puts "==> VITIS: Creando aplicación FreeRTOS..."
domain active freertos_domain
app create -name main_freertos -platform $plat_name -domain freertos_domain \
    -template "Empty Application(C)"
importsources -name main_freertos -path ./vitis/freertos
app build -name main_freertos

puts "==> VITIS: Aplicaciones compiladas."
puts "    ELF bare-metal: $ws_dir/main_baremetal/Debug/main_baremetal.elf"
puts "    ELF FreeRTOS  : $ws_dir/main_freertos/Debug/main_freertos.elf"
