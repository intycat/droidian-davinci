#!/usr/bin/env bash
# Build a fastboot-flashable Droidian image for Xiaomi davinci.
#
# The heavy lifting happens in the official Droidian rootfs builder container
# (debos + qemu-user + the arm64 rootfs templates). Our locally built
# linux-bootimage and adaptation packages are injected through the image's
# internal apt repository, so no public package repo is needed.
#
# Prerequisites (once):
#   git clone --depth 1 --branch droidian \
#       https://github.com/droidian-images/droidian src/droidian-images
#   (cd src/droidian-images && git submodule update --init --depth 1)
#
# Then:
#   ./scripts/build-kernel-docker.sh
#   ./scripts/build-adaptation-docker.sh
#   ./scripts/build-image-docker.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEBS="$ROOT/build/packages"
SRC="${DROIDIAN_IMAGES_SRC:-$ROOT/src/droidian-images}"
OUT="$ROOT/build/images"
BUILD_IMAGE="${DROIDIAN_BUILD_IMAGE:-quay.io/droidian/build-essential:current-amd64}"
ROOTFS_IMAGE="${DROIDIAN_ROOTFS_BUILDER:-quay.io/droidian/rootfs-builder:current-amd64}"
VERSION="${DROIDIAN_VERSION:-101}"
DEVICE="${DROIDIAN_DEVICE:-xiaomi_davinci}"

[ -d "$SRC/.git" ] || {
    cat >&2 <<EOF
Missing $SRC.

Clone the image definitions once:
    git clone --depth 1 --branch droidian \\
        https://github.com/droidian-images/droidian "$SRC"
    (cd "$SRC" && git submodule update --init --depth 1)
EOF
    exit 1
}

if [ ! -e "$SRC/rootfs-templates/device.yaml" ]; then
    echo "Fetching image builder submodules"
    git -C "$SRC" submodule update --init --depth 1
fi

# The kernel packages carry boot.img/dtbo.img/vbmeta.img; the adaptation
# packages carry the device configuration.
kernel_deb=$(compgen -G "$DEBS"/linux-bootimage-*-xiaomi-davinci_*.deb | head -n 1 || true)
[ -n "$kernel_deb" ] || {
    echo "No linux-bootimage package in $DEBS. Run ./scripts/build-kernel-docker.sh first."
    exit 1
}
adapt_deb=$(compgen -G "$DEBS"/adaptation-xiaomi-davinci_*.deb | head -n 1 || true)
[ -n "$adapt_deb" ] || {
    echo "No adaptation package in $DEBS. Run ./scripts/build-adaptation-docker.sh first."
    exit 1
}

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

echo "Using image definitions: $SRC"

if [ ! -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]; then
    cat >&2 <<'EOF'
No aarch64 binfmt handler found. The amd64 builder needs qemu-user-static on
the host to bootstrap and run the arm64 rootfs. Register it once with:

    docker run --rm --privileged multiarch/qemu-user-static --reset -p yes

Then rerun this script.
EOF
    exit 1
fi

install -d "$OUT" "$SRC/apt"
install -m 644 "$ROOT/image/community_devices.yml" "$SRC/community_devices.yml"

# Refresh the internal repository with the current builds only.
find "$SRC/apt" -maxdepth 1 -name '*.deb' -delete
cp -v "$DEBS"/*.deb "$SRC/apt/"
rm -f "$SRC/apt/Packages" "$SRC/apt/Packages.gz" "$SRC/apt/Release"

echo "Indexing the internal repository"
"${DOCKER[@]}" run --rm \
    -v "$SRC/apt:/repo" \
    -w /repo \
    "$BUILD_IMAGE" bash -lc '
        set -e
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq
        apt-get install -y -qq --no-install-recommends dpkg-dev apt-utils >/dev/null
        dpkg-scanpackages -m . /dev/null > Packages
        gzip -kf Packages
        apt-ftparchive release . > Release
    '

echo "Building the image with $ROOTFS_IMAGE"
echo "  version:  $VERSION"
echo "  device:   $DEVICE"
echo "  output:   $OUT"

# Mirrors the official porting guide invocation: debos needs a privileged
# container with the host /dev and cgroups to create and mount the LVM
# userdata image.
#
# A privileged container gets a snapshot of the host /dev taken when it
# starts. On hosts where udev only creates /dev/loopN on demand, the loop
# block nodes can be missing and genimage.sh then fails with
#   losetup: /dev/loop0: failed to set up loop device: No such file or directory
# because `losetup -f` still reports loop0 from sysfs. Create the nodes
# ourselves (mknod is allowed in a privileged container).
"${DOCKER[@]}" run --rm --privileged \
    -v "$OUT:/buildd/out" \
    -v /dev:/host-dev \
    -v /sys/fs/cgroup:/sys/fs/cgroup \
    -v "$SRC:/buildd/sources" \
    -e DEVICE="$DEVICE" \
    -e DROIDIAN_VERSION="$VERSION" \
    --security-opt seccomp:unconfined \
    --cgroupns host \
    "$ROOTFS_IMAGE" bash -lc '
        set -e
        # Free loop numbers may be above 7 on CI runners where snap already
        # holds loop0..loopN, so pre-create a wider range.
        [ -e /dev/loop-control ] || mknod /dev/loop-control c 10 237
        for i in $(seq 0 15); do
            [ -e "/dev/loop$i" ] || mknod "/dev/loop$i" b 7 "$i"
        done
        cd /buildd/sources
        ./generate_device_recipe.py "$DEVICE" arm64 phosh phone 30
        debos --disable-fakemachine generated/droidian.yaml
    '

# debos writes non-chroot artifacts (the zip) into its working directory,
# which is the image definitions checkout.
if compgen -G "$SRC/out/*.zip" >/dev/null; then
    cp -v "$SRC"/out/*.zip "$OUT/"
fi

echo
echo "Done. Images:"
ls -lh "$OUT"/*.zip 2>/dev/null | sed 's/^/  /' || true
