# `node/` — Scripts del cuerpo sensorial

Scripts que se ejecutan **en el nodo Android** (Termux), no en el servidor.
Ver el documento completo: [`docs/nodo-oppo-cuerpo-sensorial.md`](../docs/nodo-oppo-cuerpo-sensorial.md).

## Contenido

| Archivo | Dónde se ejecuta | Función |
|---|---|---|
| `enable-ssh.sh` | Termux | Instala `openssh`, importa claves, arranca `sshd` (puerto 8022) y wake-lock |
| `boot/10-remi-ssh.sh` | `~/.termux/boot/` | `sshd` al arranque |
| `boot/20-remi-ai.sh` | `~/.termux/boot/` | `llama-server` + loop de interacción |
| `boot/30-remi-capture.sh` | `~/.termux/boot/` | Captura continua de sensores (bucle infinito: va último) |
| `remi-interaction.py` | Termux | Lee el log incremental, resume el último evento y consulta el router LAN/local |
| `restart-loop.sh` | Termux | Reinicia el loop sin matar la sesión SSH |
| `fix-boot.sh` | Termux | Reordena los scripts de boot con prefijos numéricos |

## Punto de intercambio

Desde ADB no se puede entrar al home privado de Termux (`run-as` no es
debuggable). Todo script se sube a `/sdcard/Download/` y se lanza desde Termux:

```sh
adb push enable-ssh.sh /sdcard/Download/
# dentro de Termux:
sh /sdcard/Download/enable-ssh.sh
```

## Marcadores a reemplazar

- `<TU_CLAVE_PUBLICA_AQUI>` en `enable-ssh.sh` (o dejar `remi_key.pub` en
  `/sdcard/Download/`).
- `REMI_LAN_URL` en `boot/20-remi-ai.sh`: URL de `Remi-ai` en la LAN
  (ej. `http://192.168.x.x:8000`). Vacío = solo modelo local.

## Orden de boot (importante)

Termux:Boot ejecuta los scripts **en secuencia**; un bucle infinito bloquea a
los siguientes. Por eso: SSH primero, IA después y captura al final.
