#!/usr/bin/env bash
# Build the Droidian kernel packages in the official build container.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_DIR="$ROOT/src/kernel/xiaomi/sm6150"
PKG_DIR="$ROOT/build/packages"
IMAGE="quay.io/droidian/build-essential:current-amd64"

if [ ! -d "$KERNEL_DIR/.git" ]; then
    echo "Kernel tree not found. Run scripts/bootstrap-kernel.sh first."
    exit 1
fi
if [ ! -f "$KERNEL_DIR/debian/kernel-info.mk" ]; then
    echo "Droidian packaging not applied. Run scripts/bootstrap-kernel.sh first."
    exit 1
fi

DOCKER=(docker)
if ! docker info >/dev/null 2>&1; then
    if sudo -n docker info >/dev/null 2>&1; then
        DOCKER=(sudo docker)
    else
        echo "Docker is not accessible. Add your user to the 'docker' group or run this script with sudo."
        exit 1
    fi
fi

mkdir -p "$PKG_DIR"

echo "Building in $IMAGE"
echo "  kernel:   $KERNEL_DIR"
echo "  packages: $PKG_DIR"

"${DOCKER[@]}" run --rm \
    -v "$PKG_DIR:/buildd" \
    -v "$KERNEL_DIR:/buildd/sources" \
    -w /buildd/sources \
    -e RELENG_HOST_ARCH=arm64 \
    "$IMAGE" bash -lc '
        set -e
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y linux-packaging-snippets
        # Regenerate control from kernel-info.mk (per Droidian porting guide).
        rm -f debian/control
        debian/rules debian/control
        releng-build-package
    '

echo
echo "Done. Packages:"
ls -lh "$PKG_DIR" | sed 's/^/  /'
