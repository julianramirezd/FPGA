# vm/ — acceso a la VM PYNQ desde Fedora

Guía completa: [`../docs/ACCESO_VM.md`](../docs/ACCESO_VM.md).

Resumen:

```bash
# una vez
./install-host.sh
./launch_vm.sh
./setup-guest-from-host.sh   # instala XFCE + xrdp dentro de la VM

# cada día
./connect.sh                 # arranca la VM si hace falta y abre RDP
./connect.sh --ssh           # terminal SSH
./connect.sh --vnc           # consola de emergencia
./stop_vm.sh                 # apagado limpio
```
