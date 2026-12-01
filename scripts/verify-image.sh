#!/usr/bin/env bash
# Inspect a built Droidian fastboot image without flashing it.
#
#   ./scripts/verify-image.sh build/images/droidian-...zip
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZIP="${1:-}"
[ -n "$ZIP" ] || { echo "usage: $0 <image.zip>" >&2; exit 1; }
[ -f "$ZIP" ] || { echo "not found: $ZIP" >&2; exit 1; }
ZIP="$(readlink -f "$ZIP")"

ROOTFS_IMAGE="${DROIDIAN_ROOTFS_BUILDER:-quay.io/droidian/rootfs-builder:current-amd64}"
DOCKER=(docker)
if ! docker info >/dev/null 2>&1; then
    if sudo -n docker info >/dev/null 2>&1; then
        DOCKER=(sudo docker)
    else
        echo "docker is not accessible (see build-image-docker.sh)" >&2
        exit 1
    fi
fi

install -d "$ROOT/build/tmp"
WORK="$(mktemp -d "$ROOT/build/tmp/image.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

echo "== unpacking $ZIP"
unzip -q "$ZIP" -d "$WORK/zip"

CONF="$WORK/zip/data/device-configuration.conf"
[ -f "$CONF" ] || { echo "missing data/device-configuration.conf" >&2; exit 1; }

echo
echo "== flash configuration"
for key in FLASH_BOOTIMAGE DEVICE_IS_AB DEVICE_IS_LEGACY \
           BOOTIMAGE_SLOT_A DTBO_SLOT_A VBMETA_SLOT_A INFO_CPU \
           EXTRA_INFO_DEVICE_IDS EXTRA_KERNEL_BASE_VERSION; do
    value=$(grep -E "^${key}=" "$CONF" | tail -n 1 | cut -d= -f2- || true)
    printf '  %-28s %s\n' "$key" "${value:-<unset>}"
done
if ! grep -qE '^EXTRA_INFO_DEVICE_IDS="[^"]+' "$CONF"; then
    echo "  WARNING: no device ids; flash_all.sh will prompt instead of matching"
fi

echo
echo "== boot.img"
python3 - "$WORK/zip/data/boot.img" <<'PY'
import struct, sys

path = sys.argv[1]
data = open(path, "rb").read()
assert data[:8] == b"ANDROID!", "not an Android boot image"
fields = struct.unpack_from("<IIIIIIIIII", data, 8)
ksize, raddr, rsize, _, ssize, _, _, pagesize, hver, _ = (
    fields[0], fields[1], fields[2], fields[3], fields[4],
    fields[5], fields[6], fields[7], fields[8], fields[9],
)
cmdline = data[64:64 + 512].split(b"\0")[0].decode(errors="replace")
off = 1632
dtb_size = struct.unpack_from("<I", data, off + 16)[0]
print(f"  header v{hver}, page size {pagesize}")
print(f"  kernel {ksize} B, ramdisk {rsize} B, dtb {dtb_size} B")
print(f"  cmdline: {cmdline}")
for token in ("console=tty0", "droidian.lvm.prefer", "androidboot.hardware=qcom"):
    print(f"  {token:<32} {'ok' if token in cmdline else 'MISSING'}")
PY

echo
echo "== dtbo.img"
python3 - "$WORK/zip/data/dtbo.img" <<'PY'
import struct, sys

data = open(sys.argv[1], "rb").read()
magic, total, hsize, esize, count, table = struct.unpack_from(">IIIIII", data, 0)
assert magic == 0xD7B7AB1E, "bad dtbo magic"
print(f"  {count} entries, {len(data)} B")
for i in range(count):
    size, offset, dt_id, rev = struct.unpack_from(">IIII", data, table + i * esize)
    print(f"  entry {i}: {size} B at {offset}")
assert count == 3, "expected davinci + davinci_m0a + davinci_m0b"
PY

echo
echo "== userdata / rootfs"
"${DOCKER[@]}" run --rm -v "$WORK:/w" "$ROOTFS_IMAGE" bash -lc '
    set -e
    simg2img /w/zip/data/userdata.img /w/userdata.raw
    debugfs -R "cat /var/lib/dpkg/status" /w/userdata.raw > /w/status 2>/dev/null
    debugfs -R "ls -l /boot" /w/userdata.raw > /w/bootls 2>/dev/null
' >/dev/null

for pkg in adaptation-xiaomi-davinci adaptation-xiaomi-davinci-configs \
           linux-bootimage-xiaomi-davinci adaptation-hybris-api30-phone; do
    status=$(awk -v p="$pkg" '
        /^Package: / { cur = $2 }
        /^Status: / && cur == p { print $4 }
    ' "$WORK/status")
    printf '  %-38s %s\n' "$pkg" "${status:-MISSING}"
done

echo
echo "  /boot contents:"
sed 's/^/    /' "$WORK/bootls" | head -10

echo
echo "OK: $ZIP"
