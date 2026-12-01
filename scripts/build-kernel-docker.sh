#!/usr/bin/env bash
# Build the Droidian kernel packages in the official build container.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_DIR="$ROOT/src/kernel/xiaomi/sm6150"
PKG_DIR="$ROOT/build/packages"
IMAGE="${DROIDIAN_BUILD_IMAGE:-quay.io/droidian/build-essential:current-amd64}"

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
        cat >&2 <<'EOF'
Docker is not accessible for this user.

Fix it once with:
    sudo usermod -aG docker "$USER"
then log out and back in (or restart the session) and verify with:
    docker info

If the group was just added to the current user, this shell still has the old
group set. Either log in again or start a shell with the new group:
    newgrp docker

Alternatively, run the build manually with sudo in a terminal where you can
type your password:

    sudo docker run --rm \
        -v "$PWD/build/packages:/buildd" \
        -v "$PWD/src/kernel/xiaomi/sm6150:/buildd/sources" \
        -w /buildd/sources -e RELENG_HOST_ARCH=arm64 \
        quay.io/droidian/build-essential:current-amd64 bash

and, inside the container:

    export DEBIAN_FRONTEND=noninteractive
    apt-get update && apt-get install -y linux-packaging-snippets
    rm -f debian/control && debian/rules debian/control
    releng-build-package
EOF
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
        export DEB_BUILD_OPTIONS="parallel=$(nproc)"
        apt-get update
        apt-get install -y linux-packaging-snippets
        # Git may refuse the bind mount as "dubious ownership".
        git config --global --add safe.directory /buildd/sources
        # releng-build-package derives the changelog author from git config.
        [ -n "$(git config user.name)" ] || git config user.name "davinci port"
        [ -n "$(git config user.email)" ] || git config user.email "davinci@localhost"
        # Regenerate control from kernel-info.mk (per Droidian porting guide).
        rm -f debian/control
        debian/rules debian/control
        releng-build-package
    '

echo
echo "Done. Packages:"
ls -lh "$PKG_DIR" | sed 's/^/  /'
