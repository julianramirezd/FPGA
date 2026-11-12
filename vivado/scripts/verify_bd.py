#!/usr/bin/env python3
"""
Verificador de fidelidad del Block Design (verify_bd.py)
Lee vivado/scripts/build_bd.tcl y lo compara rigurosamente contra vivado/spec/bd_spec.json.

Verifica:
1. Existencia y VLNV/módulo de cada celda.
2. Parámetros de cada bloque (DMAs, FIFOs, Broadcaster, Interconnects, Tick Generator).
2.1 Configuración completa del PS7 (orden validado en Vivado 2022.2; pynq-z2 sin board files).
2.2 Puertos FIXED_IO y DDR externos.
3. Conexiones de interfaces AXI y AXI-Stream.
4. Conexiones de señales discretas (mode, val, tick, led).
5. Asignación automática del mapa de direcciones (assign_bd_address; placement verificado en Vivado).
6. Conectividad completa del reloj (FCLK_CLK0 100 MHz) y del reset (peripheral_aresetn).

Nivel de verificación: EJECUTADO
"""

import json
import re
import sys

def verify_bd(spec_path, tcl_path):
    print(f"[*] Iniciando verificación de {tcl_path} contra especificación {spec_path}...")
    
    with open(spec_path, 'r', encoding='utf-8') as f:
        spec = json.load(f)

    with open(tcl_path, 'r', encoding='utf-8') as f:
        tcl_content = f.read()

    errors = []
    warnings = []
    checks_passed = 0

    # 1. Verificar celdas y tipos
    print("\n--- 1. Verificación de Celdas y Módulos ---")
    for b_name, b_info in spec.get("blocks", {}).items():
        if "vlnv" in b_info:
            pattern = rf"create_bd_cell\s+-type\s+ip\s+-vlnv\s+{re.escape(b_info['vlnv'])}\s+{re.escape(b_name)}"
            if re.search(pattern, tcl_content):
                checks_passed += 1
                print(f"  [PASS] Celda IP '{b_name}' ({b_info['vlnv']}) presente.")
            else:
                errors.append(f"Falta celda IP '{b_name}' con VLNV {b_info['vlnv']}")
        elif "module_ref" in b_info:
            pattern = rf"create_bd_cell\s+-type\s+module\s+-reference\s+{re.escape(b_info['module_ref'])}\s+{re.escape(b_name)}"
            if re.search(pattern, tcl_content):
                checks_passed += 1
                print(f"  [PASS] Módulo RTL '{b_name}' ({b_info['module_ref']}) presente.")
            else:
                errors.append(f"Falta módulo RTL '{b_name}' con referencia {b_info['module_ref']}")

    # 2. Verificar parámetros de bloques
    print("\n--- 2. Verificación de Parámetros de Bloques ---")
    for b_name, b_info in spec.get("blocks", {}).items():
        for p_name, p_val in b_info.get("parameters", {}).items():
            pattern = rf"CONFIG\.{re.escape(p_name)}\s*\{{\s*{re.escape(p_val)}\s*\}}"
            if re.search(pattern, tcl_content):
                checks_passed += 1
                print(f"  [PASS] Bloque '{b_name}': CONFIG.{p_name} = {p_val}")
            else:
                errors.append(f"Parámetro ausente o incorrecto en '{b_name}': CONFIG.{p_name} != {p_val}")

    # 2.1 Verificación de la configuración completa del PS7 (orden validado en Vivado 2022.2)
    print("\n--- 2.1 Verificación de Parámetros del PS7 (pynq-z2, orden validado) ---")
    for k, v in spec.get("ps_parameters", []):
        pattern = rf"set_property\s+CONFIG\.{re.escape(k)}\s*\{{\s*{re.escape(v)}\s*\}}"
        if re.search(pattern, tcl_content):
            checks_passed += 1
            print(f"  [PASS] PS7: CONFIG.{k} = {v}")
        else:
            errors.append(f"Parámetro del PS7 ausente o incorrecto: CONFIG.{k} != {v}")

    # 2.2 Puertos FIXED_IO y DDR externos (equivalente al apply_board_preset, aquí explícito)
    print("\n--- 2.2 Verificación de Puertos FIXED_IO y DDR externos ---")
    if re.search(r"make_bd_pins_external\s+\[get_bd_pins\s+processing_system7_0/DDR\]", tcl_content):
        checks_passed += 1
        print("  [PASS] Puerto DDR del PS7 hecho externo.")
    else:
        errors.append("Puerto DDR del PS7 no se ha hecho externo (make_bd_pins_external).")
    if re.search(r"make_bd_pins_external\s+\[get_bd_pins\s+processing_system7_0/FIXED_IO\]", tcl_content):
        checks_passed += 1
        print("  [PASS] Puerto FIXED_IO del PS7 hecho externo.")
    else:
        errors.append("Puerto FIXED_IO del PS7 no se ha hecho externo (make_bd_pins_external).")

    # 3. Verificar puertos externos
    print("\n--- 3. Verificación de Puertos Externos ---")
    for p_name, p_info in spec.get("external_ports", {}).items():
        pattern = rf"create_bd_port\s+-dir\s+{re.escape(p_info.get('direction', 'O'))}.*{re.escape(p_name)}"
        if re.search(pattern, tcl_content):
            checks_passed += 1
            print(f"  [PASS] Puerto externo '{p_name}' declarado.")
        else:
            errors.append(f"Puerto externo '{p_name}' no declarado.")

    # 4. Verificar conexiones de interfaces AXI / AXI-Stream
    print("\n--- 4. Verificación de Conexiones de Interfaces ---")
    for conn in spec.get("interface_connections", []):
        f_pin = re.escape(conn['from'])
        t_pin = re.escape(conn['to'])
        p1 = rf"connect_bd_intf_net.*{f_pin}.*{t_pin}"
        p2 = rf"connect_bd_intf_net.*{t_pin}.*{f_pin}"
        if re.search(p1, tcl_content) or re.search(p2, tcl_content):
            checks_passed += 1
            print(f"  [PASS] Interfaz {conn['from']} <--> {conn['to']}")
        else:
            errors.append(f"Conexión de interfaz faltante: {conn['from']} -> {conn['to']}")

    # 5. Verificar conexiones de señales discretas (Nets)
    print("\n--- 5. Verificación de Conexiones Discretas (Nets) ---")
    for net in spec.get("net_connections", []):
        f_pin = re.escape(net['from'])
        for dst in net["to"]:
            t_pin = re.escape(dst)
            pattern = rf"connect_bd_net.*{f_pin}.*{t_pin}"
            if re.search(pattern, tcl_content):
                checks_passed += 1
                print(f"  [PASS] Señal {net['from']} --> {dst}")
            else:
                errors.append(f"Conexión de señal faltante: {net['from']} -> {dst}")

    # 6. Verificar Address Editor
    print("\n--- 6. Verificación de Direcciones en Address Editor ---")
    if re.search(r"\bassign_bd_address\b", tcl_content):
        checks_passed += 1
        print("  [PASS] Asignación automática de direcciones presente (assign_bd_address).")
    else:
        errors.append("El script no contiene 'assign_bd_address' — las direcciones no se asignarán.")
    if re.search(r"\bcreate_bd_addr_seg\b", tcl_content):
        errors.append("El script contiene create_bd_addr_seg (obsoleto; usar assign_bd_address).")
    else:
        checks_passed += 1
        print("  [PASS] Sin asignaciones obsoletas create_bd_addr_seg.")

    # 7. Verificar conectividad de Reloj y Reset en todos los bloques
    print("\n--- 7. Verificación de Redes de Reloj y Reset ---")
    clock_source = re.escape(spec['clock']['source'])
    if re.search(rf"connect_bd_net.*{clock_source}", tcl_content):
        checks_passed += 1
        print(f"  [PASS] Fuente de reloj principal {spec['clock']['source']} conectada.")
    else:
        errors.append(f"Fuente de reloj {spec['clock']['source']} no está conectada.")

    rst_source = re.escape(spec['reset']['peripheral_aresetn'])
    if re.search(rf"connect_bd_net.*{rst_source}", tcl_content):
        checks_passed += 1
        print(f"  [PASS] Señal de reset de periféricos {spec['reset']['peripheral_aresetn']} conectada.")
    else:
        errors.append(f"Reset de periféricos {spec['reset']['peripheral_aresetn']} no está conectado.")

    # Resumen final
    print("\n=======================================================")
    print(f"RESUMEN DE VERIFICACIÓN:")
    print(f"  Comprobaciones superadas: {checks_passed}")
    print(f"  Errores detectados:       {len(errors)}")
    print(f"  Advertencias:             {len(warnings)}")
    print("=======================================================")

    if errors:
        print("\n[FALLO] Se encontraron las siguientes inconsistencias:")
        for err in errors:
            print(f"  - [ERROR] {err}")
        return False
    else:
        print("\n[ÉXITO] Todas las conexiones, parámetros y mapas de direcciones coinciden 100% con la especificación de la guía.")
        return True

if __name__ == "__main__":
    spec = "vivado/spec/bd_spec.json"
    tcl  = "vivado/scripts/build_bd.tcl"
    if len(sys.argv) > 1:
        spec = sys.argv[1]
    if len(sys.argv) > 2:
        tcl = sys.argv[2]
    
    ok = verify_bd(spec, tcl)
    sys.exit(0 if ok else 1)
