# docs/ACCESO_VM.md — Usar Vivado/Vitis/PetaLinux desde Fedora

Guía del acceso diario a la VM Ubuntu 22.04 que contiene Vivado, Vitis y
PetaLinux 2022.2. El objetivo es trabajar cómodo desde Fedora sin convertir la
VM en un escritorio pesado: **RDP para las GUIs, SSH para terminales y builds**.

> **Estado actual (2026-11-12):** la VM está arrancada a mano con `-vnc :1`
> (8 GB / 4 vCPU) y **no** reenvía los puertos 22 ni 3389. Para estrenar este
> acceso hay que apagarla una vez y relanzarla con `vm/launch_vm.sh`.
>
> El directorio del disco conserva el nombre histórico
> `~/VMs/pynq-z1-2022.2/`; el target del laboratorio es la **Arty Z7-20**.
> El alias SSH `pynq-vm` y los nombres de archivo `pynq-vm.*` también son
> históricos y se conservan para no romper la instalación existente.

## 1. Arquitectura

```
Fedora 45 (Wayland)
│
├── Remmina ──RDP──► 127.0.0.1:3389 ─┐
├── ssh / VS Code ──SSH──► 127.0.0.1:2222 ─┤  red user-mode de QEMU
└── Remmina ──VNC──► 127.0.0.1:5901 ─┘  (solo consola de emergencia)
                                             │
                                             ▼
                                  Ubuntu 22.04 (KVM, qcow2)
                                  XFCE + xrdp
                                  Vivado / Vitis / PetaLinux 2022.2
```

- **RDP (xfce + xrdp)** es el modo principal: escritorio completo, portapapeles
  bidireccional, redimensionado y reconexión. Es lo más estable para las GUIs
  de Vivado y Vitis.
- **SSH** es el modo principal para PetaLinux (ncurses), builds largos, `git`,
  `rsync` y VS Code Remote-SSH.
- **VNC de QEMU** queda como consola de emergencia (por ejemplo, si xrdp no
  arranca). Solo escucha en `127.0.0.1`.
- Todos los puertos se publican **solo en loopback**; la VM no queda expuesta a
  la LAN.

## 2. Requisitos en Fedora

Ya están instalados en este equipo:

- `qemu-kvm`, `/dev/kvm` accesible por el usuario.
- `remmina` (cliente RDP/VNC).
- `openssh` y la clave `~/.ssh/id_ed25519` autorizada en la VM.
- Opcional: `virt-manager`, `virt-viewer`, `rsync`, `tmux`.

## 3. Puesta en marcha (una sola vez)

### 3.1 Apagar la VM actual

La VM que está corriendo ahora no tiene canal QMP ni SSH. Apágala desde dentro,
en la consola VNC de Remmina (`localhost:5901`):

```bash
sudo poweroff
```

Espera a que QEMU termine antes de seguir.

### 3.2 Instalar los accesos en Fedora

```bash
cd ~/Universidad/FPGA/Proyecto
./vm/install-host.sh              # alias SSH + lanzador de menú + unidad systemd
# ./vm/install-host.sh --autostart  # opcional: arrancar la VM al iniciar sesión
```

Esto añade:

- `ssh pynq-vm` en `~/.ssh/config`.
- “FPGA VM (Vivado/Vitis)” en el menú de aplicaciones.
- `pynq-vm.service` de usuario (sin activar salvo `--autostart`).

### 3.3 Arrancar la VM con los puertos nuevos

```bash
./vm/launch_vm.sh
```

Por defecto: **8 vCPU, 12 GB**, SSH `2222`, RDP `3389` y VNC `5901`. Si prefieres
el perfil que usabas ahora:

```bash
VM_CPUS=4 VM_MEM=8G ./vm/launch_vm.sh
```

### 3.4 Instalar XFCE + xrdp dentro de la VM

Con la VM arrancada y SSH disponible:

```bash
./vm/setup-guest-from-host.sh
```

El script copia `vm/guest/setup-rdp.sh` y `vm/guest/xilinx-env.sh`, instala
`xfce4`, `xrdp`, `xorgxrdp` y Mesa (unos 400–600 MB), configura la sesión y
reinicia xrdp. Pedirá tu contraseña de `sudo` de la VM.

Si SSH aún no entra, puedes hacerlo por VNC:

```bash
./vm/connect.sh --vnc
# dentro de la VM:
sudo apt update && sudo apt install -y openssh-server
# y autorizar la clave de Fedora, o copiar los scripts a mano
```

### 3.5 Conectar

```bash
./vm/connect.sh
```

Se abre Remmina contra `127.0.0.1:3389`. Usuario: `julian`; contraseña: la de
Linux dentro de la VM (autenticación PAM). La primera vez Remmina avisará del
certificado autofirmado de xrdp; acéptalo (es loopback).

## 4. Flujo diario

### 4.1 Abrir el escritorio

Desde el menú de aplicaciones o:

```bash
cd ~/Universidad/FPGA/Proyecto
./vm/connect.sh
```

Si la VM estaba apagada, el script la arranca y espera a que xrdp escuche.
`./vm/connect.sh --status` muestra VM y puertos sin abrir nada.

### 4.2 Terminal y entorno Xilinx

Dentro de XFCE abre una terminal. `~/.bashrc` carga
`~/.config/pynq-vm/xilinx-env.sh`, que detecta `~/settings.sh` o las rutas
típicas de Vivado/Vitis/PetaLinux. Así funcionan directamente:

```bash
vivado
vitis
petalinux-config --get-hw-description=...
```

Si tu instalación está en una ruta no estándar, edita
`~/.config/pynq-vm/xilinx-env.sh` o tu `~/settings.sh`.

### 4.3 SSH y VS Code

```bash
ssh pynq-vm
```

En VS Code: **Remote-SSH → Connect to Host → `pynq-vm` → Open Folder**
(`/home/julian/ProjectVM/...`). Esto es mucho más cómodo que editar dentro del
escritorio RDP y no consume ancho de banda gráfico.

### 4.4 Builds largos en `tmux`

No dejes una síntesis de Vivado o un `petalinux-build` colgando de una sesión
RDP: si se cae la conexión, puedes perder la sesión. Usa SSH + `tmux`:

```bash
ssh pynq-vm
tmux new -s build
cd ~/ProjectVM/arty_z7_20
petalinux-build
# Ctrl-b d para desconectar; tmux attach -t build para volver
```

Para Vivado en lote:

```bash
vivado -mode batch -source vivado/scripts/etapa1.tcl -journal build.jou -log build.log
```

### 4.5 Transferir archivos

Entre Fedora y la VM:

```bash
# Fedora -> VM
rsync -avP -e 'ssh -p 2222' ./vivado/ julian@127.0.0.1:~/Proyecto/vivado/

# VM -> Fedora (por ejemplo, un XSA o BOOT.BIN)
rsync -avP -e 'ssh -p 2222' \
  julian@127.0.0.1:~/VitisPlatform/hardware_wrapper.xsa ./vitis/
```

También puedes activar una carpeta compartida en Remmina (RDP → **Share
folder**); xrdp la monta en la sesión. **No compiles Vivado sobre esa carpeta**:
Vivado necesita un sistema de archivos local (ext4) para bloqueos y rendimiento.
Mantén los proyectos en `~/ProjectVM` y copia solo los artefactos finales.

## 5. Recursos y rendimiento

| Recurso | Valor por defecto | Cómo cambiarlo |
|---|---|---|
| vCPU | 8 | `VM_CPUS=6 ./vm/launch_vm.sh` |
| RAM | 12 GB | `VM_MEM=10G ./vm/launch_vm.sh` |
| SSH host | 2222 | `VM_SSH_PORT=2223 ...` |
| RDP host | 3389 | `VM_RDP_PORT=3390 ...` |
| VNC | 5901 | `VM_VNC_DISPLAY=2` (5902) o vacío para desactivar |

El host tiene 16 núcleos y ~19 GB de RAM. Deja al menos 4–6 GB para Fedora.
Vivado agradece núcleos en síntesis; 6–8 vCPU es un buen equilibrio.

Recomendaciones dentro de XFCE:

- Desactiva el compositor: **Settings → Window Manager Tweaks → Compositor**.
- Fondo de pantalla simple; evita efectos y salvapantallas.
- En Remmina usa 32 bpp y calidad alta (loopback); si va lento, baja la calidad.
- xrdp no ofrece OpenGL acelerado: la sesión usa **Mesa llvmpipe**
  (`LIBGL_ALWAYS_SOFTWARE=1`). Es estable para la UI de Vivado; para diseños
  grandes la síntesis conviene lanzarla en lote por SSH.

## 6. PetaLinux

`petalinux-config` y `petalinux-build` son de terminal. Úsalos por SSH. El
flujo actual es **XSA** (el BSP de Arty Z7-20 no existe para 2022.2):

```bash
ssh pynq-vm
source ~/settings.sh 2>/dev/null || true
cd ~/ProjectVM
WITH_DTSI=1 ./petalinux/scripts/create_project.sh ./hardware_wrapper.xsa arty_z7_20
./petalinux/scripts/build_project.sh arty_z7_20
./petalinux/scripts/package_boot.sh arty_z7_20
```

Para monitorear el build desde Fedora puedes usar `htop`, `tail -f` o
`petalinux-build -v` dentro de `tmux`.

## 7. Placa Arty Z7-20 (conectada por USB)

La Arty Z7-20 tiene **dos conectores micro-USB**. El que se usa en este
laboratorio es el marcado **`PROG UART`** (J14): un FT2232H con **dos canales**,
JTAG y UART, que el host identifica como **`0403:6010`**. El otro conector
(`UART`, J13) solo saca un segundo puerto serie (`0403:6001`) y no da JTAG.

- La consola de Linux es el canal UART a **115200 8N1**. Prueba primero
  `/dev/ttyUSB1`; si no imprime, `/dev/ttyUSB0`.
- Para arrancar PetaLinux, el **jumper de boot mode debe estar en SD**.
- La microSD **no** se expone como almacenamiento USB: el conector de la placa
  solo transporta JTAG/UART. Para escribirla desde el PC hace falta un lector
  de tarjetas USB, o bien arrancar Linux por JTAG y grabarla desde la propia
  placa con `dd`.

El USB no se pasa por RDP ni VNC: se pasa a nivel de QEMU. `vm/launch_vm.sh`
lo detecta y añade el passthrough automáticamente si `lsusb -d 0403:6010`
encuentra la placa:

```bash
lsusb -d 0403:6010        # en el host, ANTES de arrancar la VM
# Bus 001 Device 012: ID 0403:6010 Future Technology Devices International, Ltd FT2232C/D/H Dual UART/FIFO IC
```

Si aparece, apaga y relanza la VM. Si no aparece, revisa el cable (debe ser de
datos, no solo carga), el puerto `PROG UART` y que la placa esté alimentada.
Para desactivar el passthrough: `VM_USB_PASSTHROUGH=0 ./vm/launch_vm.sh`.

Dentro de la VM, con la placa ya pasada:

```bash
ls /dev/ttyUSB*          # dos canales: JTAG + UART
dmesg | tail             # verifica el FT2232H
groups | grep dialout    # el usuario debe estar en dialout
```

Si el dispositivo aparece en el host pero QEMU no arranca, revisa los permisos
sobre `/dev/bus/usb/...` (regla udev o ACL de la sesión gráfica).

Decide un único dueño del cable: o lo usa la VM (Vivado Hardware Manager y
UART dentro de la VM) o lo usa Fedora (`picocom`/OpenOCD). No lo uses en ambos
a la vez.

## 8. Problemas típicos

| Síntoma | Qué revisar |
|---|---|
| `connect.sh` dice que RDP no responde | `./vm/setup-guest-from-host.sh`; dentro de la VM `systemctl status xrdp` y `ss -ltnp \| grep 3389` |
| Pantalla negra al entrar por RDP | `~/.xsession` ejecutable y con `startxfce4`; `dbus-x11` instalado; `/var/log/xrdp-sesman.log` |
| Vivado no abre o falla OpenGL | `LIBGL_ALWAYS_SOFTWARE=1` ya está puesto; comprueba `glxinfo -B`; usa `QT_QPA_PLATFORM=xcb` |
| No funciona el portapapeles | `xrdp-chansrv` en la sesión; portapapeles activado en Remmina; reconecta |
| “port 2222/3389 already in use” | Otra VM/QEMU sigue vivo: `./vm/stop_vm.sh`, o `ss -ltnp` para identificar el proceso |
| “Failed to get shared write lock” | Hay otro QEMU usando el qcow2; apágalo antes de `qemu-img` |
| No entra SSH tras relanzar | `./vm/connect.sh --vnc` y revisa que `ssh` esté instalado y la clave autorizada |
| La VM no arranca | `tail -n 50 /run/user/$(id -u)/pynq-vm/qemu.log` |
| La sesión RDP se queda “pillada” | Cierra sesión en XFCE y reconecta; revisa `/var/log/xrdp.log` |
| El teclado no coincide | XFCE → Settings → Keyboard; xrdp usa la distribución XKB del sistema |

Apagado limpio:

```bash
./vm/stop_vm.sh          # ACPI por QMP
./vm/stop_vm.sh --force  # solo si no responde (puede no ser limpio)
```

## 9. Seguridad

- Los reenvíos están atados a `127.0.0.1`; no los cambies a `0.0.0.0` sin
  firewall y sin necesidad.
- RDP usa PAM (la contraseña de Linux) y el certificado autofirmado de xrdp.
  Como es loopback, aceptar el certificado es razonable; no expongas 3389 a la
  red del campus.
- SSH usa clave ed25519 y `ForwardX11 no`.
- La VM sale a Internet por NAT de QEMU; no tiene IP propia en la LAN.

## 10. Alternativas (si RDP no te convence)

| Opción | Cuándo usarla | Coste |
|---|---|---|
| **SPICE + libvirt/virt-manager** | Consola “nativa”, snapshots, autoarranque, redirección USB integrada | Migrar la VM de qemu manual a un dominio libvirt; GL sigue siendo software |
| **xpra** | Quieres ventanas sueltas de Vivado/Vitis integradas en Fedora | Instalar xpra en host y guest; algo más frágil con apps pesadas |
| **X2Go** | Similar a xpra, sesión NX con suspensión/reconexión | Servidor X2Go en Ubuntu 22.04 y cliente en Fedora |
| **`ssh -X`** | Un diálogo puntual, no para Vivado | GL indirecto lento; no recomendado para uso diario |
| **VNC + XFCE** | Último recurso | Sin portapapeles/redimensionado tan cómodos; más ancho de banda |

Si más adelante quieres SPICE, `virt-manager` ya está instalado y se puede
importar el qcow2 existente sin reinstalar nada; pídemelo y lo migramos.

## 11. Archivos de esta solución

```
vm/
├── launch_vm.sh              # arranque QEMU: SSH 2222, RDP 3389, VNC local
├── stop_vm.sh                # apagado ACPI por QMP
├── connect.sh                # arranca si hace falta y abre Remmina/SSH/VNC
├── install-host.sh           # alias SSH, lanzador de menú, unidad systemd
├── setup-guest-from-host.sh  # copia e instala XFCE+xrdp por SSH
├── guest/setup-rdp.sh        # instalador dentro de la VM (idempotente)
├── guest/xilinx-env.sh       # entorno Vivado/Vitis/PetaLinux en ~/.bashrc
├── remmina/pynq-vm.remmina   # plantilla de conexión RDP
├── ssh_config.pynq-vm        # fragmento para ~/.ssh/config
└── systemd/pynq-vm.service   # unidad de usuario de referencia
```

La documentación de instalación original sigue en
`docs/INSTALACION_2022.2.md`; este documento manda para el acceso diario.
