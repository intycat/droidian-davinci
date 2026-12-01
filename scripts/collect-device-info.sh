#!/usr/bin/env bash
# Read-only dump of the connected Android device.
# Writes to <repo>/device-info/. Never modifies the phone.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/device-info"
mkdir -p "$OUT"

if ! adb get-state 2>/dev/null | grep -q '^device$'; then
    echo "No adb device. Connect the phone, enable USB debugging, authorize this PC."
    adb devices -l || true
    exit 1
fi

# Strip CR so the files are pleasant on Linux.
dump() {
    local file="$1"; shift
    printf '===== %s =====\n' "$*" > "$OUT/$file"
    adb shell "$*" 2>&1 | tr -d '\r' >> "$OUT/$file" || true
}

echo "Collecting props..."
adb shell getprop 2>/dev/null | tr -d '\r' > "$OUT/props.txt" || true
grep -E '^(ro\.(vndk|vendor\.build|board|product|system|build)|ro\.boot|ro\.treble|persist\.sys\.|gsm\.|ro\.hardware)' \
    "$OUT/props.txt" > "$OUT/props-key.txt" 2>/dev/null || true

echo "Collecting partitions / mounts / cmdline..."
dump partitions.txt 'ls -l /dev/block/by-name 2>&1; echo; cat /proc/partitions'
dump partitions-fallback.txt 'ls -l /dev/block/bootdevice/by-name 2>&1'
dump mounts.txt 'cat /proc/mounts'
dump cmdline.txt 'cat /proc/cmdline'
dump cpuinfo.txt 'cat /proc/cpuinfo'
dump meminfo.txt 'cat /proc/meminfo'
dump df.txt 'df -h'
dump vendor-hw.txt 'ls -l /vendor/lib64/hw 2>&1'
dump vendor-etc.txt 'ls /vendor/etc 2>&1 | head -200'
dump super.txt 'ls -l /dev/block/by-name/super 2>&1; ls -l /dev/block/mapper 2>&1'
dump whoami.txt 'id; which su 2>&1; getenforce 2>&1'

echo "Collecting vendor props..."
{
    echo "ro.product.vendor.manufacturer=$(adb shell getprop ro.product.vendor.manufacturer 2>/dev/null | tr -d '\r')"
    echo "ro.product.vendor.model=$(adb shell getprop ro.product.vendor.model 2>/dev/null | tr -d '\r')"
    echo "ro.product.vendor.device=$(adb shell getprop ro.product.vendor.device 2>/dev/null | tr -d '\r')"
    echo "ro.vndk.version=$(adb shell getprop ro.vndk.version 2>/dev/null | tr -d '\r')"
    echo "ro.board.api_level=$(adb shell getprop ro.board.api_level 2>/dev/null | tr -d '\r')"
    echo "ro.board.platform=$(adb shell getprop ro.board.platform 2>/dev/null | tr -d '\r')"
    echo "ro.boot.dynamic_partitions=$(adb shell getprop ro.boot.dynamic_partitions 2>/dev/null | tr -d '\r')"
    echo "ro.boot.slot_suffix=$(adb shell getprop ro.boot.slot_suffix 2>/dev/null | tr -d '\r')"
    echo "ro.build.version.release=$(adb shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')"
} > "$OUT/props-vendor.txt"

echo
echo "Done. Files in: $OUT"
echo
echo "Key values:"
cat "$OUT/props-vendor.txt"
echo
echo "Partition by-name (grep interesting):"
grep -E 'userdata|vendor|super|boot|dtbo|system|cust' "$OUT/partitions.txt" 2>/dev/null || true
