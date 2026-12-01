#!/bin/sh
# Generic mobile quirks (shared with other Xiaomi ports).

# Do not start at 100% volume.
command -v pactl >/dev/null 2>&1 && pactl set-sink-volume 0 90% || true

# Some cameras change IDs across reboots. Clean stale blacklist entries.
CONF="$HOME/.config/Droidian/droidian-camera.conf"
[ -f "$CONF" ] && sed -i '/camera.*/d' "$CONF" || true
