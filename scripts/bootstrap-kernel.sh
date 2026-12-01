#!/usr/bin/env bash
# Prepare the LineageOS kernel tree for Droidian packaging.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_DIR="$ROOT/src/kernel/xiaomi/sm6150"
REPO="https://github.com/LineageOS/android_kernel_xiaomi_sm6150.git"
BRANCH="lineage-23.2"

if [ ! -d "$KERNEL_DIR/.git" ]; then
    echo "Cloning $REPO ($BRANCH, shallow)..."
    mkdir -p "$(dirname "$KERNEL_DIR")"
    git clone --depth 1 --branch "$BRANCH" "$REPO" "$KERNEL_DIR"
else
    echo "Kernel tree already present: $KERNEL_DIR"
fi

cd "$KERNEL_DIR"

# A local branch to carry Droidian packaging.
if git show-ref --verify --quiet refs/heads/droidian; then
    git checkout droidian
else
    git checkout -b droidian
fi

echo "Applying Droidian overlay..."
rm -rf debian droidian
cp -a "$ROOT/kernel/overlay/debian" .
cp -a "$ROOT/kernel/overlay/droidian" .

# Kernel version -> package names.
SUB="$(awk '/^SUBLEVEL[[:space:]]*=/{print $3; exit}' Makefile)"
[ -n "$SUB" ] || { echo "Could not read SUBLEVEL"; exit 1; }
BASE="4.14-${SUB}"
echo "Kernel base version: $BASE"

sed -i "s|^KERNEL_BASE_VERSION = .*|KERNEL_BASE_VERSION = ${BASE}|" debian/kernel-info.mk
if [ -f debian/control ]; then
    sed -i -E "s|4\.14-[0-9]+|${BASE}|g" debian/control
fi

# Find where the Qualcomm DTS live in this tree.
if [ -d arch/arm64/boot/dts/vendor/qcom ]; then
    DTS_DIR="arch/arm64/boot/dts/vendor/qcom"
elif [ -d arch/arm64/boot/dts/qcom ]; then
    DTS_DIR="arch/arm64/boot/dts/qcom"
else
    DTS_DIR=""
fi

if [ -n "$DTS_DIR" ]; then
    echo "DTS dir: $DTS_DIR"
    BASE_DTB="$DTS_DIR/xiaomi-sdmmagpie.dtb"
    OVERLAY_DTB="$DTS_DIR/davinci-sdmmagpie-overlay.dtbo"
    if [ ! -f "${BASE_DTB%.dtb}.dts" ]; then
        echo "ERROR: expected base DTS ${BASE_DTB%.dtb}.dts not found."
        echo "       davinci's boot image uses the shared xiaomi-sdmmagpie base DTB;"
        echo "       adjust KERNEL_IMAGE_DTB in debian/kernel-info.mk manually."
        exit 1
    fi
    if [ ! -f "${OVERLAY_DTB%.dtbo}.dts" ]; then
        echo "ERROR: expected overlay DTS ${OVERLAY_DTB%.dtbo}.dts not found."
        echo "       adjust KERNEL_IMAGE_DTB_OVERLAY in debian/kernel-info.mk manually."
        exit 1
    fi
    sed -i "s|^KERNEL_IMAGE_DTB = .*|KERNEL_IMAGE_DTB = ${BASE_DTB}|" debian/kernel-info.mk
    sed -i "s|^KERNEL_IMAGE_DTB_OVERLAY = .*|KERNEL_IMAGE_DTB_OVERLAY = ${OVERLAY_DTB}|" debian/kernel-info.mk
    echo "base DTB:    $BASE_DTB"
    echo "dtbo:        $OVERLAY_DTB"
fi

if find arch/arm64/boot/dts -iname '*davinci*' | grep -q .; then
    echo "davinci DTS found:"
    find arch/arm64/boot/dts -iname '*davinci*' | sed 's/^/  /'
else
    echo "WARNING: no davinci DTS found in this tree."
    echo "         This kernel tree may not include davinci; check before building."
fi

echo
echo "Next:"
echo "  $ROOT/scripts/set-datapart.sh   # once the phone is connected"
echo "  $ROOT/scripts/build-kernel-docker.sh"
echo
echo "Do not forget to review debian/kernel-info.mk (DTB paths, clang, cmdline)."
