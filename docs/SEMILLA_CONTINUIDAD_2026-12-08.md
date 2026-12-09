# Semilla de continuidad — 2026-12-08

Documento para retomar el proyecto mañana (o en cualquier momento) sin repetir
trabajo. Pensado para una persona o un agente.

## Semilla legible por máquina

```json
{
  "project_id": "REMI_NODO_OPPO_V4",
  "date": "2026-12-08",
  "device": {
    "model": "OPPO CPH2783",
    "soc": "MediaTek MT6835",
    "abi": "arm64-v8a",
    "android": "16 (SDK 36)",
    "ram_gb": 3.6,
    "serial": "<SERIAL>",
    "root": false
  },
  "access": {
    "usb_adb": "adb forward tcp:8022 tcp:8022",
    "network": "ssh oppo  (alias en ~/.ssh/config; Tailscale <IP_TAILSCALE>:8022)",
    "termux_user": "<USUARIO_TERMUX>",
    "exchange_point": "/sdcard/Download/"
  },
  "running": {
    "sshd": true,
    "llama_server": "127.0.0.1:8080",
    "interaction_loop": true,
    "sensor_capture": true,
    "boot_persistence": true,
    "boot_scripts": ["10-remi-ssh.sh", "20-remi-ai.sh", "30-remi-capture.sh"],
    "boot_hardened": true,
    "boot_note": "20-remi-ai.sh verifica /health antes de arrancar el server (evita huérfanos que no escuchan), relanza la captura si no hay termux-sensor y el loop si no existe; probado idempotente"
  },
  "model": {
    "name": "qwen2.5-1.5b-instruct-q4_k_m",
    "bytes": 1117320736,
    "compiled_locally": true,
    "engine": "llama.cpp (llama-server)",
    "threads": 2,
    "ctx": 512
  },
  "metrics": {
    "generation_tps": 11.8,
    "latency_p50_ms": 3448,
    "latency_p95_ms": 4980,
    "thermal_before": 3,
    "thermal_after": 0,
    "mem_available_mb_before": 841,
    "mem_available_mb_after": 1162
  },
  "router": {
    "implemented": true,
    "file": "~/remi/remi-interaction.py",
    "env": ["REMI_LAN_URL", "REMI_LAN_MODEL", "REMI_LAN_TTL", "REMI_MIN_INTERVAL", "REMI_MAX_TOKENS"],
    "prefers": "lan",
    "fallback": "local",
    "record_field": "engine"
  },
  "pending": [
    "Configurar REMI_LAN_URL cuando la mente LAN (Remi-ai/Ollama) esté activa",
    "Voz: STT/TTS en el nodo (micrófono ya habilitado en Termux:API)",
    "Panel mínimo de observabilidad (latencia, temperatura, memoria en el JSONL)",
    "Verificar que Termux no sea matado por lmkd en sesiones largas"
  ],
  "do_not_retry": [
    "pm grant de permisos runtime desde ADB (SecurityException)",
    "run-as com.termux (not debuggable)",
    "RUN_COMMAND de Termux vía ADB (permiso dangerous)",
    "termux-sensor --samples (usar -n, -d, -s)",
    "pkill -f dentro de una sesión SSH cuya línea de comando contiene el patrón (se mata a sí misma)"
  ],
  "publicado": {
    "repo": "https://github.com/Lokituxedo/Remi-ai",
    "doc": "docs/nodo-oppo-cuerpo-sensorial.md",
    "scripts": "node/"
  }
}
```

## Estado al cierre

- Nodo OPPO operativo y autónomo tras reboot: SSH, `llama-server` local,
  loop de interacción y captura de sensores persistentes vía Termux:Boot.
- Router de inferencia LAN/local implementado y probado (con LAN caída cae a
  local; registra `engine`).
- Documento técnico y scripts publicados en la repo.

## Cómo retomar mañana

1. Verificar acceso (USB o Tailscale):
   ```sh
   adb devices            # o: ssh oppo 'echo ok'
   ```
2. Verificar servicios:
   ```sh
   ssh oppo 'pgrep -f "[l]lama-server" && pgrep -f "[r]emi-interaction" && pgrep -f "[t]ermux-sensor"'
   ssh oppo 'wget -q -O /dev/null http://127.0.0.1:8080/health && echo health:OK'
   ```
3. Revisar últimas respuestas:
   ```sh
   ssh oppo 'tail -n 5 ~/remi/responses.jsonl'
   ```
4. Si algo no corre: `ssh oppo 'sh ~/remi/restart-loop.sh'` (loop) o el
   boot script correspondiente.
5. Si Termux fue matado (lmkd): abrir Termux en el dispositivo y ejecutar
   `sh /sdcard/Download/enable-ssh.sh`.

## Invariantes

- Sin root; no tocar `co.sitic.pp` (bloqueo de operadora suspendido con
  `pm suspend`, reversible con `pm unsuspend`).
- Captura al final del orden de boot (bucle infinito).
- Inferencia con `-c` explícito (el contexto por defecto provoca OOM kill) y
  `-t 2` (big.LITTLE: 2 núcleos grandes es lo más rápido).
- Datos de sensores de menores: tratarlos como sensibles.
