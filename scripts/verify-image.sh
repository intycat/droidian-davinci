#!/usr/bin/env bash
# Inspect a built Droidian fastboot image without flashing it.
#
#   ./scripts/verify-image.sh build/images/droidian-...zip
#
# The userdata image contains an LVM physical volume, so the rootfs is
# inspected through a privileged container (loop device + LVM activation).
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
for key in FLASH_BOOTIMAGE USERDATA_FLASHING_METHOD DEVICE_IS_AB \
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
ksize, raddr, rsize, _, ssize, _, _, pagesize, hver, _ = fields
cmdline = data[64:64 + 512].split(b"\0")[0].decode(errors="replace")
dtb_size = struct.unpack_from("<I", data, 1632 + 16)[0]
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
echo "== userdata / rootfs (LVM)"
# A privileged container gets a snapshot of the host /dev, so make sure the
# loop nodes exist before losetup needs them.
"${DOCKER[@]}" run --rm --privileged \
    -v "$WORK:/w" \
    --security-opt seccomp:unconfined \
    "$ROOTFS_IMAGE" bash -lc '
        set -e
        [ -e /dev/loop-control ] || mknod /dev/loop-control c 10 237
        for i in 0 1 2 3 4 5 6 7; do
            [ -e "/dev/loop$i" ] || mknod "/dev/loop$i" b 7 "$i"
        done

        simg2img /w/zip/data/userdata.img /w/userdata.raw
        DEV=$(losetup -f)
        losetup "$DEV" /w/userdata.raw
        cleanup() {
            vgchange -an droidian >/dev/null 2>&1 || true
            losetup -d "$DEV" >/dev/null 2>&1 || true
        }
        trap cleanup EXIT

        # There is no udev inside the container, so /dev/mapper nodes (and
        # the /dev/droidian symlinks) are only created by mknodes *after*
        # the LVs have been activated.
        vgscan --mknodes >/dev/null
        vgchange -ay droidian >/dev/null
        vgscan --mknodes >/dev/null
        LV=$(readlink -f /dev/droidian/droidian-rootfs)
        [ -b "$LV" ] || { echo "droidian-rootfs LV not found" >&2; exit 1; }

        debugfs -R "cat /var/lib/dpkg/status" "$LV" > /w/status 2>/dev/null
        debugfs -R "ls -l /boot" "$LV" > /w/bootls 2>/dev/null
        debugfs -R "cat /etc/hostname" "$LV" > /w/hostname 2>/dev/null || true
    '

for pkg in adaptation-xiaomi-davinci adaptation-xiaomi-davinci-configs \
           linux-bootimage-xiaomi-davinci android-system-gsi-30 \
           adaptation-hybris-api30-phone; do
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
