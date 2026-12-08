#!/data/data/com.termux/files/usr/bin/sh
# fix-boot.sh - Reordena los scripts de Termux:Boot y arranca sshd ya.
# Uso: sh /sdcard/Download/fix-boot.sh
export PATH=/data/data/com.termux/files/usr/bin:$PATH
export HOME=/data/data/com.termux/files/home
B="$HOME/.termux/boot"
cd "$B" || { echo "no existe $B"; exit 1; }

# Orden correcto: ssh primero, IA despues, captura (bucle infinito) al final.
[ -f remi-ssh.sh ]     && mv -f remi-ssh.sh 10-remi-ssh.sh
[ -f remi-ai.sh ]      && mv -f remi-ai.sh 20-remi-ai.sh
[ -f remi-capture.sh ] && mv -f remi-capture.sh 30-remi-capture.sh
[ -f 30-remi-capture.sh ] && cp -f 30-remi-capture.sh /sdcard/Download/remi-capture.sh 2>/dev/null

ssh-keygen -A >/dev/null 2>&1
pgrep -f sshd >/dev/null 2>&1 || sshd
termux-wake-lock 2>/dev/null

echo "== ~/.termux/boot =="; ls -l "$B"
pgrep -f sshd >/dev/null && echo "sshd: CORRIENDO" || echo "sshd: NO"
