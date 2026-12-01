########################################################################
# Kernel settings
########################################################################

VARIANT = android
KERNEL_BASE_VERSION = 4.14-357

# LineageOS sm6150-common BoardConfigCommon.mk:
#   BOOTIMG_HEADER_VERSION=2, dtb in bootimg, separate dtbo partition.
# No datapart= by default: Halium auto-detects the partition labelled
# "userdata" (see mountroot in initramfs-tools-halium). Leaving it out avoids
# flashing a boot image that points at a non-existent device. If the device
# cannot be detected, scripts/set-datapart.sh appends an explicit value.
# Do not put systempart= here (Halium requirement).
KERNEL_BOOTIMAGE_CMDLINE = console=ttyMSM0,115200n8 earlycon=msm_geni_serial,0x880000 androidboot.hardware=qcom androidboot.console=ttyMSM0 service_locator.enable=1 lpm_levels.sleep_disabled=1 loop.max_part=7 console=tty0 droidian.lvm.prefer v4l2loopback.devices=2 v4l2loopback.video_nr=62,63 v4l2loopback.card_label=Droidian_back,Droidian_front v4l2loopback.exclusive_caps=1,1 v4l2loopback.max_buffers=2 noirqdebug audit=0

DEVICE_VENDOR = xiaomi
DEVICE_MODEL = davinci
DEVICE_FULL_NAME = Xiaomi Mi 9T / Redmi K20

# LineageOS uses sdmsteppe-perf_defconfig + vendor/davinci.config.
# The device fragment lives in droidian/davinci.config, the Halium/Droidian
# fragments in droidian/common_fragments/ (vendored from
# droidian-devices/common_fragments, branch 4.14-android).
KERNEL_DEFCONFIG = vendor/sdmsteppe-perf_defconfig
KERNEL_CONFIG_USE_FRAGMENTS = 1
KERNEL_CONFIG_EXTRA_FRAGMENTS = common_fragments/container.config common_fragments/debug.config

# davinci boots a common SM6150/SM7150 (sdmmagpie) DTB plus the davinci
# overlay from the separate dtbo partition. `make dtbs` builds the base DTB
# as a prerequisite of the overlay, so this path is correct even though it is
# not listed in dtb-y directly.
KERNEL_IMAGE_WITH_DTB = 1
KERNEL_IMAGE_DTB = arch/arm64/boot/dts/qcom/xiaomi-sdmmagpie.dtb
KERNEL_IMAGE_WITH_DTB_OVERLAY = 1
KERNEL_IMAGE_DTB_OVERLAY = arch/arm64/boot/dts/qcom/davinci-sdmmagpie-overlay.dtbo
KERNEL_IMAGE_WITH_DTB_OVERLAY_IN_KERNEL = 0
# The stock dtbo partition contains davinci, davinci_m0a and davinci_m0b; the
# bootloader picks one by dtbo_idx. Pack all three in the same order as LOS.
KERNEL_IMAGE_DTB_OVERLAY_CONFIGURATION = debian/dtbo_config.cfg
KERNEL_IMAGE_DTB_OVERLAY_DTB_DIRECTORY = arch/arm64/boot/dts/qcom

KERNEL_BOOTIMAGE_PAGE_SIZE = 4096
KERNEL_BOOTIMAGE_BASE_OFFSET = 0x00000000
KERNEL_BOOTIMAGE_KERNEL_OFFSET = 0x00008000
KERNEL_BOOTIMAGE_INITRAMFS_OFFSET = 0x01000000
KERNEL_BOOTIMAGE_SECONDIMAGE_OFFSET = 0x00f00000
KERNEL_BOOTIMAGE_TAGS_OFFSET = 0x00000100
KERNEL_BOOTIMAGE_DTB_OFFSET = 0x1f00000
KERNEL_BOOTIMAGE_VERSION = 2

########################################################################
# Android verified boot
########################################################################

DEVICE_VBMETA_REQUIRED = 1
DEVICE_VBMETA_IS_SAMSUNG = 0

########################################################################
# Automatic flashing on package upgrades
########################################################################

FLASH_ENABLED = 1
# davinci is Treble-ized but A-only. This makes flash-bootimage use the
# /dev/disk/by-partlabel/{boot,dtbo,vbmeta} targets and DEVICE_IS_AB=no.
FLASH_IS_AONLY = 1
# NOT legacy: davinci has both dtbo and vbmeta partitions. Setting
# FLASH_IS_LEGACY_DEVICE=1 would make flash-bootimage silently skip them
# (see flash-bootimage's legacy branch), leaving a mismatched dtbo after a
# kernel upgrade.
FLASH_IS_LEGACY_DEVICE = 0

# Leave manufacturer/model unset so flash-bootimage falls back to the CPU
# string. The model string varies between Mi 9T and Redmi K20 and depends on
# the installed firmware region; scripts/collect-device-info.sh prints the
# real values. Fill these in once we have a dump.
FLASH_INFO_MANUFACTURER =
FLASH_INFO_MODEL =
# Verified against /proc/cpuinfo dumps for SM7150 Xiaomi devices.
FLASH_INFO_CPU = Qualcomm Technologies, Inc SM7150
# fastboot "product" values: Mi 9T / Redmi K20 are both davinci, the Indian
# Redmi K20 reports davinciin. flash_all.sh refuses to flash anything else.
FLASH_INFO_DEVICE_IDS = davinci davinciin

########################################################################
# Kernel build settings
########################################################################

BUILD_CROSS = 1
BUILD_TRIPLET = aarch64-linux-android-
BUILD_CLANG_TRIPLET = aarch64-linux-gnu-
BUILD_CC = clang

# The kernel's own build.config.common points at clang-r383902 (clang 11).
# Droidian ships 10.0 and 12.0; start with 12.0 and fall back to 10.0/14.0
# if the 4.14-openela backports need a different toolchain.
CLANG_VERSION = 12.0-r416183b
CLANG_CUSTOM = 0
BUILD_PATH = /usr/lib/llvm-android-$(CLANG_VERSION)/bin

# clang-android-$(CLANG_VERSION) is prepended automatically by
# linux-packaging-snippets. Keep the rest of the cross toolchain here.
DEB_TOOLCHAIN = device-tree-compiler, linux-initramfs-halium-generic:arm64, binutils-aarch64-linux-gnu, gcc-4.9-aarch64-linux-android, g++-4.9-aarch64-linux-android, libgcc-4.9-dev-aarch64-linux-android-cross
DEB_BUILD_ON = amd64
DEB_BUILD_FOR = arm64
KERNEL_ARCH = arm64
KERNEL_BUILD_TARGET = Image.gz
