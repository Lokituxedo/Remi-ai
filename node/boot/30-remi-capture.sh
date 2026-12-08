#!/data/data/com.termux/files/usr/bin/sh
# Arranque automatico de captura Remi en el OPPO (Termux:Boot).
# Instalar en: ~/.termux/boot/remi-capture.sh   (chmod +x)
# Requiere: Termux:API + Termux:Boot y el paquete termux-api.

export PATH=/data/data/com.termux/files/usr/bin:$PATH
export HOME=/data/data/com.termux/files/home
mkdir -p "$HOME/remi"

# Sensores utiles para analisis de movimiento (acel, giro, rotacion, gravedad).
SENSORS="stk8329_acc,oem-pseudo-gyro,rot_vec,linear_acc,gravity"

# Log en almacenamiento publico si se puede (verificable por ADB desde el host);
# si no hay acceso, queda en el home privado de Termux.
LOG="$HOME/remi/sensors.jsonl"
if touch /sdcard/Download/.remi_rw 2>/dev/null; then
  rm -f /sdcard/Download/.remi_rw
  LOG="/sdcard/Download/remi-sensors.jsonl"
fi

command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock

# Gancho opcional: interaccion local de Remi (si existe).
[ -x "$HOME/remi/remi-interaction.sh" ] && "$HOME/remi/remi-interaction.sh" &

while true; do
  if command -v termux-sensor >/dev/null 2>&1; then
    # 100 muestras a 10 Hz (~10 s por bloque), luego se reevalua el log.
    termux-sensor -s "$SENSORS" -d 100 -n 100 >> "$LOG" 2>&1
  else
    echo "$(date) termux-sensor no disponible" >> "$LOG"
  fi
  # Rotar si supera 50 MB para no llenar el almacenamiento.
  if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 52428800 ]; then
    mv -f "$LOG" "$LOG.1"
  fi
  sleep 1
done
