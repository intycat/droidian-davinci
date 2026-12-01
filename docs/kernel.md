# Ядро

## Источник

- Репозиторий: `https://github.com/LineageOS/android_kernel_xiaomi_sm6150`
- Ветка: `lineage-23.2`
- Версия: `4.14.357-openela`
- Локальный клон: `src/kernel/xiaomi/sm6150` (shallow, depth=1)

Дерево `sm6150` — общее для Qualcomm-платформ семейства (SM6150/SM7125/SM7150).
davinci-specific настройки лежат в `arch/arm64/configs/vendor/davinci.config`,
базовый конфиг — `vendor/sdmsteppe-perf_defconfig`.

## Пакетинг Droidian

Droidian собирает ядро как Debian-пакет через
[`linux-packaging-snippets`](https://github.com/droidian/linux-packaging-snippets).
В `kernel/overlay/` лежит готовый overlay:

```
kernel/overlay/
├── debian/
│   ├── control          # сгенерирован из control.in, коммитится как fallback
│   ├── rules            # подключает kernel-snippet.mk
│   ├── kernel-info.mk   # версия, defconfig, cmdline, offsets, toolchain
│   └── source/format
└── droidian/
    ├── davinci.config   # копия vendor/davinci.config из LOS
    └── common_fragments/
        ├── halium.config      # из droidian-devices/common_fragments:4.14-android
        ├── droidian.config    # оттуда же
        ├── container.config   # Docker/Waydroid networking (extra fragment)
        └── debug.config       # pstore (extra fragment)
```

`scripts/bootstrap-kernel.sh` **полностью пересоздаёт** `debian/` и `droidian/`
в клоне из этого overlay (чтобы не оставалось старых файлов), создаёт ветку
`droidian` и подставляет актуальную версию ядра в имена пакетов.

`debian/changelog` и `debian/compat` намеренно отсутствуют: `releng-build-package`
генерирует changelog, а compat объявлен через `debhelper-compat (= 13)` в
`debian/control`. Так же устроены рабочие репозитории Droidian-ядер (например,
`linux-android-fxtec-pro1x`).

## Конфигурация

В `kernel-info.mk`:

```make
KERNEL_DEFCONFIG = vendor/sdmsteppe-perf_defconfig
KERNEL_CONFIG_USE_FRAGMENTS = 1
KERNEL_CONFIG_EXTRA_FRAGMENTS = common_fragments/container.config common_fragments/debug.config
```

`linux-packaging-snippets` сам добавляет:

```
droidian/common_fragments/halium.config
droidian/common_fragments/droidian.config
droidian/davinci.config
```

Порядок merge: common → device → extra. Фрагменты `common_fragments/` взяты
из ветки `4.14-android` репозитория
[`droidian-devices/common_fragments`](https://github.com/droidian-devices/common_fragments).

Проверка merge без кросс-сборки (делается на хосте, ничего не собирает кроме
kconfig):

```bash
cd src/kernel/xiaomi/sm6150
O=$PWD/../../../build/configtest
make -s ARCH=arm64 O="$O" vendor/sdmsteppe-perf_defconfig
scripts/kconfig/merge_config.sh -m -O "$O" "$O/.config" \
    droidian/common_fragments/halium.config \
    droidian/common_fragments/droidian.config \
    droidian/davinci.config \
    droidian/common_fragments/container.config \
    droidian/common_fragments/debug.config
make -s ARCH=arm64 O="$O" KCONFIG_ALLCONFIG="$O/.config" alldefconfig
grep -E '^CONFIG_(MACH_XIAOMI_DAVINCI|BUILD_ARM64_DT_OVERLAY|TI_DRV8846|ANDROID_BINDER_DEVICES|CGROUPS|USER_NS)=' "$O/.config"
```

На 2026-12-02 merge проходит, ключевые опции выставлены:
`CONFIG_MACH_XIAOMI_DAVINCI=y`, `CONFIG_BUILD_ARM64_DT_OVERLAY=y`,
`CONFIG_TI_DRV8846=y`, `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder,..."`.

После первого boot'а проверить LXC:

```bash
sudo lxc-checkconfig
```

Типичные требования LXC/Waydroid:

- `CGROUPS`, `MEMCG`, `CPUSETS`, `CGROUP_DEVICE`, `CGROUP_FREEZER`
- `NAMESPACES` (user/pid/net/uts/ipc)
- `SECCOMP_FILTER`
- `VETH`, `BRIDGE`, `TUN`, `NETFILTER`, `NF_NAT`
- `OVERLAY_FS`, `FUSE_FS`, `DM_CRYPT`, `DM_VERITY`, `BLK_DEV_DM`
- `USB_CONFIGFS` + `USB_F_FS`, `USB_F_MTP` (USB-функции)

`CONFIG_SQUASHFS` в текущем defconfig выключен, `CONFIG_DEBUG_FS` тоже.
Для boot'а они не нужны; включить, если понадобятся Waydroid-образы или
отладка GPU. `v4l2loopback` в этом 4.14-дереве отсутствует — параметры
`v4l2loopback.*` в cmdline пока инертны.

## Boot image

Параметры взяты из LOS `sm6150-common/BoardConfigCommon.mk`:

| Параметр | Значение |
|---|---|
| `BOARD_KERNEL_IMAGE_NAME` | `Image.gz` |
| `BOARD_KERNEL_PAGESIZE` | `4096` |
| `BOARD_KERNEL_BASE` | `0x00000000` |
| `BOARD_INCLUDE_DTB_IN_BOOTIMG` | `true` |
| `BOARD_KERNEL_SEPARATED_DTBO` | `true` |
| header version | `2` |

### DTB и DTBO

davinci использует **общий** base DTB `xiaomi-sdmmagpie.dtb` + overlay
`davinci-sdmmagpie-overlay.dtbo` из отдельного раздела `dtbo`.

Важная деталь: `xiaomi-sdmmagpie.dtb` не указан в `dtb-y` напрямую — он
собирается как prerequisite overlay'а через `dtbo-base` (см.
`arch/arm64/boot/dts/qcom/Makefile` и `scripts/Makefile.dtbo`). Поэтому в
`kernel-info.mk`:

```make
KERNEL_IMAGE_DTB = arch/arm64/boot/dts/qcom/xiaomi-sdmmagpie.dtb
KERNEL_IMAGE_DTB_OVERLAY = arch/arm64/boot/dts/qcom/davinci-sdmmagpie-overlay.dtbo
```

`CONFIG_MACH_XIAOMI_DAVINCI=y` (из `davinci.config`) через `select` включает
`MACH_XIAOMI_SDMMAGPIE` → `MACH_XIAOMI`, а `CONFIG_BUILD_ARM64_DT_OVERLAY=y`
уже есть в `sdmsteppe-perf_defconfig`, так что overlay реально собирается.

В `dtbo`-разделе стока лежат три overlay'я (`davinci`, `davinci_m0a`,
`davinci_m0b`), и загрузчик выбирает по `dtbo_idx`. Поэтому в сборку
включены все три через `debian/dtbo_config.cfg` (порядок как в LOS):
`KERNEL_IMAGE_DTB_OVERLAY_CONFIGURATION = debian/dtbo_config.cfg`,
`KERNEL_IMAGE_DTB_OVERLAY_DTB_DIRECTORY = arch/arm64/boot/dts/qcom`.
Если `LANG`/локаль ломает сортировку имён — не полагаться на glob, cfg
фиксирует порядок явно.

### Toolchain

`build.config.common` самого ядра ссылается на `clang-r383902` (clang 11).
В репозитории Droidian есть 10.0, 12.0, 14.0, 17.0. Стартуем с
`clang-android-12.0-r416183b` (ближайший к 11); при ошибках пробовать 10.0
или 14.0, меняя только `CLANG_VERSION` в `kernel-info.mk`.

`BUILD_PATH = /usr/lib/llvm-android-$(CLANG_VERSION)/bin`.
`clang-android-$(CLANG_VERSION)` автоматически попадает в `DEB_TOOLCHAIN`
(это делает snippet).

## Сборка

```bash
./scripts/bootstrap-kernel.sh
./scripts/set-datapart.sh        # телефон подключён
./scripts/build-kernel-docker.sh
```

Результат: `build/packages/linux-*.deb`.

### Docker

Сейчас (2026-12-02) демон запущен, но пользователь `kptmx` не в группе
`docker`, поэтому скрипт падает. Исправить один раз:

```bash
sudo usermod -aG docker "$USER"
# затем перелогиниться (или выполнить `newgrp docker` в новом терминале)
docker info
```

Альтернатива без перелогина — запускать скрипт через `sudo`, но тогда
`sudo` должен быть беспарольным или запросит пароль в терминале.

## Первый boot и логи

1. Прошить `boot.img` (из `linux-bootimage-...deb`) в `boot`.
2. `dtbo` — из того же пакета или от LOS 23.2.
3. Смотреть:
   - USB-сеть Droidian: `ssh droidian@172.16.42.1` (пароль по умолчанию `1234`);
   - `dmesg`, `journalctl -b`;
   - pstore/ramoops (`/sys/fs/pstore`) — в davinci ramoops зарезервирован;
   - `sudo lxc-checkconfig`, `systemctl status lxc@android`.

## Известные риски

- **Clang.** 4.14-openela 2026 года может не собраться clang 12. Fallback:
  10.0 → 14.0 → 17.0. Если ни один не подходит, искать патчи LOS для
  используемого ими clang.
- **DTB.** Неправильный base DTB/overlay → bootloop без вывода. Проверять
  распаковкой стокового/LOS `boot.img` (`unpackbootimg`) и `dtbo.img`.
- **Vendor mount.** Если vendor логический (super), Halium может не найти его
  без правок initramfs. См. `docs/decisions.md`.
- **`datapart=`.** В cmdline его нет: Halium сам ищет раздел с меткой
  `userdata` (`mountroot` в initramfs-tools-halium). Если автоопределение не
  сработает, `scripts/set-datapart.sh` допишет явный путь в `kernel-info.mk`.
- **Recovery/vbmeta.** `FLASH_IS_LEGACY_DEVICE=0`: davinci имеет разделы
  `dtbo` и `vbmeta`, и `flash-bootimage` должен их прошивать. Режим legacy
  молча их пропускает.
