#!/usr/bin/env bash
# Detect userdata block device on the phone and put it into kernel-info.mk.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KI="$ROOT/kernel/overlay/debian/kernel-info.mk"

if [ ! -f "$KI" ]; then
    echo "Missing $KI"
    exit 1
fi

if ! adb get-state 2>/dev/null | grep -q '^device$'; then
    echo "No adb device."
    exit 1
fi

BYNAME="$(adb shell readlink -f /dev/block/by-name/userdata 2>/dev/null | tr -d '\r' || true)"
if [ -z "$BYNAME" ] || [ "$BYNAME" = "/dev/block/by-name/userdata" ]; then
    BYNAME="$(adb shell readlink -f /dev/block/bootdevice/by-name/userdata 2>/dev/null | tr -d '\r' || true)"
fi

case "$BYNAME" in
    /dev/block/*) ;;
    *)
        echo "Could not resolve userdata (got: '$BYNAME')."
        echo "Inspect device-info/partitions.txt and set datapart= manually."
        exit 1
        ;;
esac

echo "userdata -> $BYNAME"
if grep -q 'datapart=' "$KI"; then
    sed -i "s|datapart=[^ ]*|datapart=$BYNAME|" "$KI"
else
    # kernel-info.mk ships without datapart= so that Halium auto-detects the
    # "userdata" partition on a first boot. Append it explicitly if requested.
    sed -i "/^KERNEL_BOOTIMAGE_CMDLINE = / s|\$| datapart=$BYNAME|" "$KI"
fi
grep -n 'datapart=' "$KI"
echo "Updated $KI"
