#!/usr/bin/env bash
# Build adaptation-xiaomi-davinci in the official Droidian build container.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/adaptation"
OUT="$ROOT/build/packages"
IMAGE="${DROIDIAN_BUILD_IMAGE:-quay.io/droidian/build-essential:current-amd64}"

if [ ! -f "$SRC/debian/control" ]; then
    echo "Missing $SRC/debian/control"
    exit 1
fi

DOCKER=(docker)
if ! docker info >/dev/null 2>&1; then
    if sudo -n docker info >/dev/null 2>&1; then
        DOCKER=(sudo docker)
    else
        cat >&2 <<'EOF'
Docker is not accessible for this user.

Add the user to the docker group (once):
    sudo usermod -aG docker "$USER"

If the group was just added, this shell still has the old group set. Log in
again or start a shell with the new group:
    newgrp docker
EOF
        exit 1
    fi
fi

mkdir -p "$OUT"

echo "Building in $IMAGE"
echo "  source:   $SRC"
echo "  packages: $OUT"

"${DOCKER[@]}" run --rm \
    -v "$SRC:/buildd/sources" \
    -v "$OUT:/buildd/out" \
    -w /buildd/sources \
    "$IMAGE" bash -lc '
        set -e
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends \
            build-essential debhelper dpkg-dev fakeroot
        dpkg-buildpackage -b -uc -us
        cp -v /buildd/*.deb /buildd/out/
        # Keep the bind-mounted source tree free of debhelper leftovers.
        debian/rules clean
    '

echo
echo "Done. Packages:"
ls -lh "$OUT"/*.deb 2>/dev/null | sed 's/^/  /'
