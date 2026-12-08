#!/data/data/com.termux/files/usr/bin/sh
# restart-loop.sh - Reinicia el loop de interacción sin matar la sesión SSH.
export PATH=/data/data/com.termux/files/usr/bin:$PATH
export HOME=/data/data/com.termux/files/home
pkill -f "remi-interaction" 2>/dev/null
sleep 1
REMI_MIN_INTERVAL=8 REMI_MAX_TOKENS=32 ${REMI_LAN_URL:+REMI_LAN_URL=$REMI_LAN_URL} \
  nohup python3 "$HOME/remi/remi-interaction.py" >"$HOME/remi/interaction.out" 2>&1 </dev/null &
sleep 2
pgrep -f remi-interaction >/dev/null && echo "loop: CORRIENDO" || echo "loop: NO"
