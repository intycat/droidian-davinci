# droidian-davinci

Droidian port for Xiaomi Mi 9T / Redmi K20 (`davinci`, Qualcomm SM7150).

| | |
|---|---|
| Halium | 11 / API 30 |
| Kernel | LineageOS `lineage-23.2`, Linux 4.14.357-openela |
| Rootfs | Droidian 101, Phosh phone |
| Install | fastboot image, LVM on `userdata` |

## Status

Kernel, adaptation, and fastboot image build successfully. The image has not
been boot-tested on hardware yet.

A stock MIUI Android 11 vendor partition is required. The current crDroid
vendor is a logical Android 16 partition and will not work with Halium api30.

## Layout

```
kernel/overlay/   Droidian kernel packaging and config fragments
adaptation/       adaptation-xiaomi-davinci source package
image/            community_devices.yml for droidian-images
scripts/          host setup, builds, device info, ROM download
docs/             device notes and decisions
src/              external clones (kernel, droidian-images), gitignored
```

## Requirements

- Linux x86_64, Docker, ~40 GB free disk
- `git`, `curl`, `python3`, `adb`, `fastboot`
- Docker usable without sudo
- Image builds only: aarch64 binfmt

```bash
docker run --rm --privileged multiarch/qemu-user-static --reset -p yes
```

## Build

```bash
./scripts/bootstrap-kernel.sh          # clone kernel, apply overlay
./scripts/build-kernel-docker.sh       # linux-*.deb
./scripts/build-adaptation-docker.sh   # adaptation-*.deb
./scripts/build-image-docker.sh        # fastboot image
```

Outputs:

- `build/packages/*.deb`
- `build/images/droidian-UNOFFICIAL-phosh-phone-xiaomi_davinci-api30-arm64-*.zip`

## GitHub Actions

`.github/workflows/build.yml` builds kernel packages, adaptation packages, and
the fastboot image on GitHub-hosted runners, then uploads `droidian-image`.
Run it from the Actions tab. See [docs/ci.md](docs/ci.md).

## Install

1. Flash stock MIUI `V12.1.4.0.RFJMIXM` (Android 11, global) to restore the
   physical vendor partition with VNDK 30:

   ```bash
   ./scripts/fetch-miui-rom.sh
   tar -xzf build/rom/davinci_global_V12.1.4.0.RFJMIXM.tgz -C build/rom
   cd build/rom/davinci_global_images_V12.1.4.0.RFJMIXM_*/
   adb reboot bootloader
   ./flash_all.sh
   ```

2. Confirm the vendor is A11 again: `ro.vndk.version=30`,
   `ro.vendor.build.version.sdk=30`, and `by-name/vendor` points to a
   physical `sdaN` partition. `/vendor` may still show up as `dm-*`
   because of dm-verity; that is expected.

3. Unzip the Droidian image and flash it:

   ```bash
   cd build/images
   unzip droidian-UNOFFICIAL-phosh-phone-xiaomi_davinci-api30-arm64-*.zip
   cd droidian-UNOFFICIAL-*/
   adb reboot bootloader
   ./flash_all.sh
   ```

Requires an unlocked bootloader. `userdata` is erased. The Droidian image
writes `boot`, `dtbo`, `vbmeta`, and `userdata`; it does not touch
`vendor`/`super`.

## Device notes

- A-only, no A/B slots.
- API 30 is the last vendor level Xiaomi shipped for davinci.
- Image builds only need `boot`, `dtbo`, `vbmeta`, and `userdata`; a logical
  vendor cannot be mounted by Halium, hence the stock A11 step.

## Documentation

- [docs/decisions.md](docs/decisions.md)
- [docs/image.md](docs/image.md)
- [docs/ci.md](docs/ci.md)
- [docs/debugging.md](docs/debugging.md)

## Links

- Droidian porting guide: <https://github.com/droidian/porting-guide>
- LineageOS davinci: <https://wiki.lineageos.org/devices/davinci/>
- Kernel: <https://github.com/LineageOS/android_kernel_xiaomi_sm6150>
- Device tree: <https://github.com/LineageOS/android_device_xiaomi_davinci>
