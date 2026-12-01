#!/usr/bin/env bash
# Verify the host has what the port needs.
set -u

ok=0
warn=0

say()  { printf '%-28s %s\n' "$1" "$2"; }
have() { command -v "$1" >/dev/null 2>&1; }

echo "== commands =="
for c in git curl python3 adb fastboot docker; do
    if have "$c"; then say "$c" "OK ($(command -v "$c"))"; ok=$((ok+1));
    else say "$c" "MISSING"; warn=$((warn+1)); fi
done
for c in repo; do
    if have "$c"; then say "$c" "OK"; else say "$c" "missing (optional, only for full Android builds)"; fi
done

echo
echo "== docker =="
if have docker; then
    if docker info >/dev/null 2>&1; then
        say "docker daemon" "OK"
    elif sudo -n docker info >/dev/null 2>&1; then
        say "docker daemon" "OK via sudo (scripts will use sudo docker)"
    else
        say "docker daemon" "NOT ACCESSIBLE for this shell"
        if id -nG "$USER" 2>/dev/null | grep -qw docker; then
            say "docker group" "present, but not in this shell: run 'newgrp docker' or re-login"
        else
            say "docker group" "user not a member: sudo usermod -aG docker \"$USER\""
        fi
        warn=$((warn+1))
    fi
fi

echo
echo "== resources =="
avail_kb=$(df -Pk "$(dirname "$0")/.." | awk 'NR==2 {print $4}')
avail_gb=$((avail_kb / 1024 / 1024))
say "free disk" "${avail_gb} GiB"
if [ "$avail_gb" -lt 40 ]; then say "disk" "WARNING: kernel + images need more"; warn=$((warn+1)); fi
say "cpu threads" "$(nproc)"
mem_gb=$(awk '/MemTotal/ {printf "%d", $2/1024/1024}' /proc/meminfo)
say "ram" "${mem_gb} GiB"

echo
echo "== adb =="
adb devices -l 2>/dev/null | sed 's/^/  /'

echo
if [ "$warn" -gt 0 ]; then
    echo "There are warnings above; fix them before a full build."
    exit 1
fi
echo "Host looks good."
