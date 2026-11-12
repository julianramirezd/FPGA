# docs/INSTALACION_2022.2.md — Instalación de Vivado + Vitis + PetaLinux 2022.2 en este PC

Decisión del estudiante (2026-11-11): **VM KVM con Ubuntu 22.04 (recomendado)** + **versión 2022.2** (la de la guía). Migración a **PYNQ-Z2**: la VM existente (`~/VMs/pynq-z1-2022.2/`) se reutiliza para el target PYNQ-Z2; las rutas de referencia se actualizan a `pynq-z2-2022.2`. La placa PYNQ-Z2 es el target ahora; la VM permite completar hasta generar `hardware_wrapper.xsa`, compilar `.elf`s y construir la imagen de Linux.

## 1. Resumen de la máquina

| Recurso | Valor |
|---|---|
| SO host | Fedora 45 Workstation (x86_64) |
| CPU | 16 núcleos · KVM disponible (`/dev/kvm`, `qemu-system-x86_64` 11.1.3) |
| RAM | 19 GB (disponibles ≈ 14 GB) |
| Disco `/home` | 749 GB libres |
| Tools AMD instalados | **ninguno** |
| Instaladores AMD | no hay en Descargas |
| Usuario | grupo `dialout` ✓ (UART) |

Fedora **no está soportado** por PetaLinux (y no es sistema oficial de Vivado/Vitis 2022.2), por eso se usa la VM con Ubuntu Server 22.04 LTS.

## 2. Archivos de la VM

Directorio: `~/VMs/pynq-z1-2022.2/`

```
~/VMs/pynq-z1-2022.2/
├── ubuntu-22.04.5-live-server-amd64.iso   # ~2 GB (releases.ubuntu.com, SHA256 verificado)
│     9bc6028870aef3f74f4e16b900008179e78b130e6b0b9a140635434a46aa98b0
└── ubuntu-jammy.qcow2                     # 200 GB (sparse, qcow2)
```

## 3. Lanzar la instalación de Ubuntu (una vez)

```bash
qemu-system-x86_64 \
  -enable-kvm -name pynq-z1-2022-2 -machine q35 -cpu host \
  -smp 8 -m 12288 \
  -drive file=/home/julian/VMs/pynq-z1-2022.2/ubuntu-jammy.qcow2,if=virtio \
  -cdrom /home/julian/VMs/pynq-z1-2022.2/ubuntu-22.04.5-live-server-amd64.iso \
  -boot d \
  -netdev user,id=net0,hostfwd=tcp::2222-:22 \
  -device virtio-net-pci,netdev=net0 \
  -vga virtio
```

- Instalador Ubuntu Server 22.04: idioma español, teclado, disco **qcow2 de 200 GB** (usar todo), hostname/usuario a tu gusto, instala **OpenSSH server** (recomendable para SSH desde el host a `localhost:2222`).
- Tras reiniciar y comprobar que arranca, **apaga y** relanzar **sin** `-cdrom` ni `-boot d` (o `-boot c`):

```bash
qemu-system-x86_64 -enable-kvm -name pynq-z1-2022-2 -machine q35 -cpu host \
  -smp 8 -m 12288 \
  -drive file=/home/julian/VMs/pynq-z1-2022.2/ubuntu-jammy.qcow2,if=virtio \
  -netdev user,id=net0,hostfwd=tcp::2222-:22 -device virtio-net-pci,netdev=net0 \
  -vga virtio
# o por SSH: ssh -p 2222 <usuario>@localhost
```

> **Acceso diario (recomendado desde 2026-11-12):** no lances QEMU a mano.
> Usa `vm/launch_vm.sh` (SSH 2222 + RDP 3389 + VNC local 5901) y
> `vm/connect.sh` para abrir el escritorio XFCE por RDP. La instalación única de
> xrdp está en `vm/setup-guest-from-host.sh`. Guía completa:
> [`docs/ACCESO_VM.md`](ACCESO_VM.md).

## 4. Dentro de la VM: entorno y dependencias de PetaLinux

```bash
sudo apt update && sudo apt upgrade -y
# Paquetes habituales de PetaLinux 2022.2 (Ubuntu 20.04/22.04, según Xilinx ug1144 §2).
# La lista exacta (por versión) está en ug1144, tabla "PetaLinux Tools Installation Checklist".
# Verificar allí si algo falta; no son inventados:
sudo apt install -y build-essential git gcc g++ make cmake zlib1g-dev \
  libncurses5-dev libncursesw5-dev libtinfo6 libtinfo-dev libglib2.0-dev \
  autoconf automake bison flex libssl-dev libselinux1-dev \
  python3 python3-pexpect texinfo unzip python3-pip
```

> ug1144 (PetaLinux Tools Reference Guide) es la fuente de verdad; si un paso de instalación de la VM se queja, compara con ese documento.

## 5. Descarga e instalación de Vivado + Vitis 2022.2 (Unified Installer)

Requisito: **cuenta AMD gratuita** en Xilinx (www.xilinx.com → Sign In). Descarga:

**AMD → Downloads → Vivado ML Edition / Unified Installer** → Linux, versión **2022.2**. Marca:
- **Vivado** (el instalador ML incluye Vivado y Vitis; elige Standard/WebPACK — gratis, soporta XC7Z020 del PYNQ-Z2; no requiere archivo de licencia).
- Dispositivos: puedes limitar la instalación a **Zynq-7000** para ahorrar espacio/tiempo.

Instalación (dentro de la VM; GUI o por lotes):

```bash
chmod +x Xilinx_Unified_2022.2_*.bin
sudo ./Xilinx_Unified_2022.2_*.bin           # GUI interactivo
# o por lotes (reproducible):
sudo ./Xilinx_Unified_2022.2_*.bin --batchInstall -p InstallConfig.txt
```

Directorio típico: `/opt/Xilinx/Vivado/2022.2`, `/opt/Xilinx/Vitis/2022.2`.

Verificación en la VM:

```bash
source /opt/Xilinx/Vivado/2022.2/settings64.sh && vivado -version
source /opt/Xilinx/Vitis/2022.2/settings64.sh  && vitis -version   # o vitis -help
which xsct
```

## 6. Descarga e instalación de PetaLinux 2022.2

Misma página de descargas AMD → **PetaLinux** → versión **2022.2** (installer `.bin` para Linux). (Es un instalador independiente del Unified Installer.)

```bash
chmod +x petalinux-v2022.2-*.run
./petalinux-v2022.2-*.run --dir /opt/petalinux/2022.2   # necesita sudo o directorio del usuario
source /opt/petalinux/2022.2/settings.sh && petalinux-util --version
```

> Si se instala en un PATH no estándar, los scripts de `petalinux/scripts/` de este repo toman `settings.sh` desde `/opt/petalinux/2022.2/settings.sh` (ajustable por argumento en los scripts).

## 7. Board files Digilent (PYNQ-Z2) para Vivado

El proyecto del curso (`scripts/fix_ps_preset.tcl`) asume que están instalados. En tu entorno (Vivado 2022.2, solo Zynq-7000) se ha verificado:

- El catálogo integrado `data/xhub/boards/XilinxBoardStore` **solo contiene placas Xilinx** (VCU/KCU…) — **no trae pynq-z2** (y su catálogo en línea no está expuesto por Tcl como `xhub::*` en esta versión).
- El repo `Digilent/vivado-boards` (clonado en `/tmp/vivado-boards`, `new/board_files`) **ya no incluye pynq-z2** (solo arty/basys3/zybo/zedboard…).

La vía oficial restante es el **catálogo en línea de Vivado Store** (Tools → Vivado Store / Board Store, buscador `pynq-z2`, Install, requiere tu cuenta AMD). Tras instalarlo, comprobación en consola Tcl: `get_board_parts` debe listar `www.digilentinc.com:pynq-z2:part0:1.0`.

Después del store, el script del curso `scripts/fix_ps_preset.tcl` aplica el preset del PS en el BD:

```tcl
set_property board_part www.digilentinc.com:pynq-z2:part0:1.0 [current_project]
open_bd_design [get_files hardware.bd]
apply_bd_automation ... (ver el script completo en el repo del curso)
validate_bd_design; save_bd_design
```

**Si el store falla en línea**: plan B = extraer la configuración del PS (DDR/FIXED_IO/MIO) del BD del docente (`ProcesamientoAvanzadoFPGA/lab_fsm/lab_fsm.srcs/sources_1/bd/hardware/hardware.bd`) y fijarla explícitamente en `build_bd.tcl` (el `apply_bd_automation` actual va dentro de `catch` y falla en silencio sin board files).

## 8. Arranque por la mañana (orden de trabajo en la VM)

1. `cd ~/Universidad/FPGA/Proyecto && ./vm/connect.sh` (arranca la VM si hace falta y abre RDP; ver `docs/ACCESO_VM.md`).
2. `source /opt/Xilinx/Vivado/2022.2/settings64.sh` → abre el proyecto (el nuestro, `vivado/`, o el del curso `lab_fsm/` si quieres compararlo).
3. Sigue `docs/CHECKLIST_ESTUDIANTE.md` **Fase 1 → Fase 6**. Recuerda: el hardware (PYNQ-Z2/SD/cable) **aún no está disponible**: las Fases 5-6 (PetaLinux + placa) quedan pendientes; pero puedes generar `hardware_wrapper.xsa` (Fase 3), compilar las apps standalone/FreeRTOS (Fase 4) y la imagen de Linux (Fase 5) sin placa.
4. Cuando llegue la placa: udev/permisos JTAG+UART (`ftdi_sio`) → `sudo usermod -aG dialout $USER` (dentro de la VM si pasamos USB, o en Fedora) y pasar el USB al guest con:
   ```bash
   -device usb-host,vendorid=0x0403,productid=0x6014   # PYNQ-Z2 FTDI dual
   # permisos: /dev/bus/usb requiere regla udev o ejecutar qemu con sudo (o grupo usb)
   ```
   *(Su alternativa simple: programar/captar UART desde Fedora con OpenOCD/UrJTAG/picocom; fuera del alcance actual.)*

## 9. Tamaños y tiempos estimados

- Ubuntu Server: 2 GB descarga · instalación ~10 min.
- Unified Installer (Zynq-7000 only): descarga ~3–8 GB · instalado ~15–40 GB. *(Instalación completa de todos los dispositivos: 30–50 GB.)*
- PetaLinux 2022.2: descarga ~1 GB · instalado ~5–15 GB.
- Imágenes/capas PetaLinux: +10 GB.
- **Total recomendado**: disco `.qcow2` 200 GB ✓ (holgura).

## 10. Estado actual (2026-11-11)

- [x] VM definida: `ubuntu-jammy.qcow2` 200 GB (sparse) creado en `~/VMs/pynq-z1-2022.2/`
- [x] ISO Ubuntu 22.04.5 descargada (SHA256 verificado)
- [x] Instalar Ubuntu Server 22.04 en la VM (§3) — **EJECUTADO** (2026-11-11): arranca y responde por SSH `localhost:2222` (usuario `julian`, hostname `fisica`, Ubuntu 22.04.5 LTS, kernel 5.15.0-203-generic, KVM `q35`). Menú de arranque OK. Único aviso "Failed unmounting /cdrom" esperado (ISO virtual abierta en QEMU).
- [x] Script de lanzamiento: `~/VMs/pynq-z1-2022.2/launch_vm.sh` (sin `-cdrom`)
- [x] Dependencias instaladas (§4): Ubuntu 22.04.5 actualizado + toolchain (`gcc g++ make cmake autoconf bison flex python3-pexpect ...`) — **EJECUTADO** 2026-11-11
- [x] SSH por clave desde Fedora (`ssh -p 2222 julian@localhost`, key ed25519 `id_ed25519`, sin password)
- [ ] Escritorio remoto RDP (XFCE + xrdp) desde Fedora — **PREPARADO** (2026-11-12): scripts en `vm/` y guía `docs/ACCESO_VM.md`; falta apagar la VM actual, relanzarla con `vm/launch_vm.sh` y ejecutar `vm/setup-guest-from-host.sh`.
- [x] Disco LVM extendido: `/` = 195 GB (−6% uso) — **EJECUTADO**
- [x] Instaladores copiados a la VM (scp) y verificados: `Xilinx_Unified_2022.2_1014_8888_Lin64.bin` (272 MB) y `petalinux-v2022.2-10141622-installer.run` (2.6 GB, MD5 `8ee3e168ed891b467d248789cea8e484` ✅)
- [x] `wi_authentication_key` generada (AuthTokenGen, vía consola interactiva del usuario)
- [x] Vivado + Vitis 2022.2 (§5) — **EJECUTADO** en VM (2026-11-11): Vitis instaló primero e incluye Vivado; `vitis -version`/`vivado -version` OK; `xsct` operativo con `xvfb-run`; creación de plataforma (standalone + freertos10_xilinx, tick 1000 Hz, heap ≥ 64 KB) correcta; apps `main_baremetal.elf` y `main_freertos.elf` compiladas con `xsct` (EXIT:0, 0 warnings). Hardware NO verificado aún.
- [x] PetaLinux 2022.2 (§6) — **EJECUTADO COMPLETAMENTE** en VM (2026-11-11): SDK instalado; `petalinux-create -t project -s /home/julian/pynq_z1.bsp -n pynq_z1` OK → proyecto `/home/julian/ProjectVM/pynq_z1`; `petalinux-build` OK (6528 tareas, 1851 reutilizadas, 0 errores; `images/linux/` con `image.ub`, `rootfs.tar.gz`, `rootfs.cpio.gz`, `u-boot.bin`, `zynq_fsbl.elf`, `system.dtb`, `config`, `boot.scr`, `pl.dtbo`, `pxelinux.cfg`); `petalinux-package --boot --fsbl images/linux/zynq_fsbl.elf --fpga images/linux/system.bit --u-boot --format BIN` OK → `BOOT.BIN` generado (`PETALINUX_EXIT:0` / `PACKAGE_EXIT:0`).
- [x] Board files Digilent (§7) — **NO DISPONIBLES** en Vivado 2022.2 (ni catálogo, ni repo, ni web). Alternativa justificada en `docs/HALLAZGOS_GUIA.md` §12: PS7 configurado desde el preset del BSP del docente; BD validada por Vivado 2022.2 (validate_bd_design OK, bitstream generado, 0 errores).
- [ ] SD card / placa — **REQUIERE HARDWARE** (microSD, PYNQ-Z2, UART). `sd_prepare.sh` sigue **solo generado** (por seguridad; requiere tu OK y dispositivo SD correcto).
- [ ] Ejecutar `docs/CHECKLIST_ESTUDIANTE.md` Fases 1–5
- [ ] Cuando haya placa: Fases 5–7 + `[PENDIENTE-ESTUDIANTE]` en `docs/guia_completa.md`
