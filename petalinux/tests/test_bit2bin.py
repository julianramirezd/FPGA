#!/usr/bin/env python3
"""
Suite de pruebas para bit2bin.py (test_bit2bin.py)
Nivel de verificación: EJECUTADO

Prueba:
1. Construcción de un archivo .bit sintético válido con cabeceras 'a', 'b', 'c', 'd', 'e'
   y palabra de sincronía Xilinx AA 99 55 66.
2. Conversión a .bin usando petalinux/scripts/bit2bin.py.
3. Verificación de byte-swap (66 55 99 aa) y ausencia total de texto/metadatos en el .bin.
4. Pruebas negativas con entradas mal formadas (claves corruptas) para comprobar que los assert saltan.
"""

import os
import struct
import subprocess
import sys
import tempfile

def create_synthetic_bit(output_path, corrupt_key=None, corrupt_e=False):
    prefix_data = b'\x00\x09\x0f\xf0\x0f\xf0\x0f\xf0\x00'
    prefix_len = len(prefix_data)

    header = bytearray()
    header += struct.pack('>H', prefix_len)
    header += prefix_data
    header += b'\x00\x01' # 2 bytes separador

    # Campos a, b, c, d
    fields = [
        (b'a', b'hardware_wrapper.ncd;UserID=0xFFFFFFFF'),
        (b'b', b'7z020clg400'),
        (b'c', b'2026/11/10'),
        (b'd', b'19:00:00')
    ]

    for key, val in fields:
        if corrupt_key and key == corrupt_key:
            header.append(ord('z')) # clave corrupta
        else:
            header += key
        header += struct.pack('>H', len(val))
        header += val

    # Campo e (payload)
    if corrupt_e:
        header.append(ord('x')) # 'e' ausente
    else:
        header.append(ord('e'))

    # Payload con palabra de sincronía Xilinx Series-7: AA 99 55 66
    sync_word = b'\xaa\x99\x55\x66'
    payload = sync_word + b'\x12\x34\x56\x78\x00\x00\x00\x00\xff\xff\xff\xff' * 4
    header += struct.pack('>I', len(payload))
    header += payload

    with open(output_path, 'wb') as f:
        f.write(header)
    return payload

def run_test():
    print("[*] Iniciando suite de pruebas de bit2bin.py...")
    script_path = os.path.abspath("petalinux/scripts/bit2bin.py")

    with tempfile.TemporaryDirectory() as tmpdir:
        valid_bit = os.path.join(tmpdir, "valid.bit")
        valid_bin = os.path.join(tmpdir, "valid.bin")

        # 1. Prueba positiva con .bit sintético válido
        print("--- 1. Prueba positiva con .bit sintético válido ---")
        payload = create_synthetic_bit(valid_bit)
        ret = subprocess.run([sys.executable, script_path, valid_bit, valid_bin], capture_output=True, text=True)
        assert ret.returncode == 0, f"bit2bin.py falló con código {ret.returncode}: {ret.stderr}"

        # Validar tamaño
        bin_data = open(valid_bin, 'rb').read()
        assert len(bin_data) == len(payload), f"Tamaño incorrecto: {len(bin_data)} vs esperado {len(payload)}"
        print(f"  [PASS] Tamaño del archivo .bin coincide exactamente con el payload ({len(bin_data)} bytes).")

        # Validar byte-swap de palabra de sincronía: AA 99 55 66 -> 66 55 99 aa
        expected_sync = b'\x66\x55\x99\xaa'
        actual_sync = bin_data[0:4]
        assert actual_sync == expected_sync, f"Sync word erróneo: {actual_sync.hex()} vs esperado {expected_sync.hex()}"
        print(f"  [PASS] Primeros 4 bytes son exactamente {actual_sync.hex()} (sync word con byte swap).")

        # Validar segundo bloque de 4 bytes: 12 34 56 78 -> 78 56 34 12
        expected_second = b'\x78\x56\x34\x12'
        assert bin_data[4:8] == expected_second, "Segundo dword no coincide con byte-swap"
        print("  [PASS] Reordenamiento de palabras de 32 bits comprobado.")

        # Validar que NO exista texto legible de la cabecera
        assert b"hardware_wrapper" not in bin_data, "Error: el nombre del diseño permanece en el .bin"
        assert b"7z020" not in bin_data, "Error: el nombre del FPGA permanece en el .bin"
        assert b"2026/11/10" not in bin_data, "Error: la fecha permanece en el .bin"
        print("  [PASS] Se comprobó que el .bin está limpio de cabeceras y texto ASCII.")

        # 2. Pruebas negativas: comprobar que campos corruptos disparan los assert
        print("\n--- 2. Pruebas negativas (entradas mal formadas) ---")
        
        # Test negativo 1: clave 'b' corrupta
        neg_bit_b = os.path.join(tmpdir, "bad_b.bit")
        neg_bin_b = os.path.join(tmpdir, "bad_b.bin")
        create_synthetic_bit(neg_bit_b, corrupt_key=b'b')
        ret_b = subprocess.run([sys.executable, script_path, neg_bit_b, neg_bin_b], capture_output=True, text=True)
        assert ret_b.returncode != 0 and "AssertionError" in ret_b.stderr
        print("  [PASS] Clave 'b' corrupta disparó AssertionError correctamente.")

        # Test negativo 2: clave 'e' corrupta
        neg_bit_e = os.path.join(tmpdir, "bad_e.bit")
        neg_bin_e = os.path.join(tmpdir, "bad_e.bin")
        create_synthetic_bit(neg_bit_e, corrupt_e=True)
        ret_e = subprocess.run([sys.executable, script_path, neg_bit_e, neg_bin_e], capture_output=True, text=True)
        assert ret_e.returncode != 0 and "AssertionError" in ret_e.stderr
        print("  [PASS] Clave 'e' ausente disparó AssertionError correctamente.")

    print("\n[ÉXITO] Todas las pruebas positivas y negativas de bit2bin.py pasaron exitosamente.")

if __name__ == "__main__":
    run_test()
