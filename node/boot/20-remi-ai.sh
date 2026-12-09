#!/data/data/com.termux/files/usr/bin/sh
# remi-ai.sh - Arranque de la IA local Remi en el OPPO (Termux:Boot).
# Instalar en: ~/.termux/boot/remi-ai.sh   (chmod +x)
# NO lanza la captura de sensores: eso ya lo hace ~/.termux/boot/remi-capture.sh.
export PATH=/data/data/com.termux/files/usr/bin:$PATH
export HOME=/data/data/com.termux/files/home
cd "$HOME" || exit 1
termux-wake-lock 2>/dev/null
mkdir -p "$HOME/remi"

# Mente en LAN (Remi-ai). Vacio = solo modelo local. Ej: http://192.168.11.50:8000
export REMI_LAN_URL="${REMI_LAN_URL:-}"
export REMI_LAN_MODEL="${REMI_LAN_MODEL:-}"

# Esperar modelo (max 5 min)
i=0
while [ ! -s "$HOME/model.gguf" ] && [ $i -lt 30 ]; do sleep 10; i=$((i+1)); done
[ -s "$HOME/model.gguf" ] || exit 0

[ -x "$HOME/llama.cpp/build/bin/llama-server" ] || exit 0
sleep 10

# Captura: si no hay sensor corriendo, lanzarla (bucle corto, no bloqueante).
if ! pgrep -f "[t]ermux-sensor" >/dev/null 2>&1; then
  nohup sh "$HOME/.termux/boot/30-remi-capture.sh" >"$HOME/remi/capture.out" 2>&1 </dev/null &
fi

# Servidor LLM: solo arranca uno nuevo si /health no responde.
# Un proceso huérfano de Termux anterior puede existir sin escuchar.
if ! wget -q -O /dev/null http://127.0.0.1:8080/health 2>/dev/null; then
  pkill -f "[l]lama-server" 2>/dev/null; sleep 2
  nohup "$HOME/llama.cpp/build/bin/llama-server" -m "$HOME/model.gguf" \
    -c 512 -n 32 -t 2 --host 127.0.0.1 --port 8080 \
    >"$HOME/remi/llama-server.log" 2>&1 &
fi

# Esperar /health (max 2 min)
i=0
while [ $i -lt 24 ]; do
  wget -q -O /dev/null http://127.0.0.1:8080/health 2>/dev/null && break
  sleep 5; i=$((i+1))
done

# Loop de interaccion
if ! pgrep -f "[r]emi-interaction" >/dev/null 2>&1; then
  REMI_MIN_INTERVAL=8 REMI_MAX_TOKENS=32 REMI_LAN_URL="$REMI_LAN_URL" \
    REMI_LAN_MODEL="$REMI_LAN_MODEL" \
    nohup python3 "$HOME/remi/remi-interaction.py" >"$HOME/remi/interaction.out" 2>&1 &
fi
