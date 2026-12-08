#!/data/data/com.termux/files/usr/bin/sh
# remi-ssh.sh - Arranca sshd al boot (Termux:Boot) para acceso remoto por USB/Tailscale.
export PATH=/data/data/com.termux/files/usr/bin:$PATH
export HOME=/data/data/com.termux/files/home
termux-wake-lock 2>/dev/null
sleep 20
ssh-keygen -A >/dev/null 2>&1
pgrep -f sshd >/dev/null 2>&1 || sshd
