#!/data/data/com.termux/files/usr/bin/sh
# enable-ssh.sh - Habilita SSH en Termux del OPPO CPH2783 (puerto 8022).
# Uso: sh /sdcard/Download/enable-ssh.sh
# Ejecutar DENTRO de Termux, no por ADB.

export PATH=/data/data/com.termux/files/usr/bin:$PATH
export HOME=/data/data/com.termux/files/home

# Clave publica del host que administra el nodo. Reemplazar por la tuya
# (ssh-keygen -t ed25519 -C "tu-nodo") o dejar remi_key.pub en /sdcard/Download/.
AUTH_KEY="ssh-ed25519 <TU_CLAVE_PUBLICA_AQUI> tu-clave@host"

echo "== 1/5 openssh =="
pkg install -y openssh termux-api >/dev/null 2>&1 || { echo "ERROR: pkg install openssh"; exit 1; }

echo "== 2/5 authorized_keys =="
mkdir -p "$HOME/.ssh"; chmod 700 "$HOME/.ssh"; touch "$HOME/.ssh/authorized_keys"
KEY_SRC="/sdcard/Download/remi_key.pub"
{
  echo "$AUTH_KEY"
  [ -f "$KEY_SRC" ] && cat "$KEY_SRC"
} | while IFS= read -r k; do
  [ -n "$k" ] || continue
  grep -qF "$k" "$HOME/.ssh/authorized_keys" || echo "$k" >> "$HOME/.ssh/authorized_keys"
done
chmod 600 "$HOME/.ssh/authorized_keys"
echo "authorized_keys: $(wc -l < "$HOME/.ssh/authorized_keys") clave(s)"

echo "== 3/5 host keys + wake-lock =="
ssh-keygen -A >/dev/null 2>&1
command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock

echo "== 4/5 sshd =="
pkill -f sshd 2>/dev/null; sleep 1
sshd
sleep 1
RUN=0
pgrep -f sshd >/dev/null 2>&1 && RUN=1
[ "$RUN" = 0 ] && ps -A 2>/dev/null | grep -q '[s]shd' && RUN=1
if [ "$RUN" = 1 ]; then echo "sshd: CORRIENDO"; else echo "sshd: NO arranco (diagnostico: sshd -d)"; fi

echo "== 5/5 datos de conexion =="
echo "usuario: $(whoami)"
echo "puerto : 8022"
echo "lan    : $(ip -4 addr show wlan0 2>/dev/null | sed -n 's/.*inet \([0-9.]*\).*/\1/p')"
echo "host USB: adb forward tcp:8022 tcp:8022 ; ssh -p 8022 $(whoami)@127.0.0.1"
