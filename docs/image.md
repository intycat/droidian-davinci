# Провижининг образа (fastboot)

Цель — один `zip`, который через `./flash_all.sh` пишет в устройство:

* `boot`, `dtbo`, `vbmeta` — из наших kernel-пакетов;
* `userdata` — LVM-образ с корневой ФС Droidian (rootfs + наша адаптация).

Образ собирается официальным `rootfs-builder` контейнером
(`debos` + шаблоны `droidian-releng/rootfs-templates`), как в
[porting guide](https://github.com/droidian/porting-guide/blob/master/rootfs-creation.md).

## Почему не recovery-zip

Официальный generic `droidian-...-rootfs-api30-arm64-*.zip` для recovery
кладёт `rootfs.img` файлом в `/data` и требует TWRP/sideload. Fastboot-образ
использует LVM на разделе `userdata`, поддерживает FDE и не требует recovery.
Для davinci это предпочтительнее, т.к. `recovery` — отдельный раздел 64 MiB,
и держать там TWRP ради установки не нужно.

## Предусловия

1. Разблокированный bootloader.
2. **Stock vendor Android 11** на устройстве. Fastboot-образ пишет только
   `boot`, `dtbo`, `vbmeta`, `userdata`; `vendor`/`super` остаются как есть.
   crDroid (A13/A14) оставляет другой vendor, и Halium api30 с ним не
   заработает. Вернуть сток: fastboot-ROM `davinci_global_images_V12.5.2.0.RFJCNXM`
   (или региональный аналог), затем снова разблокировать/прошить boot.
3. Собранные пакеты:

   ```bash
   ./scripts/build-kernel-docker.sh
   ./scripts/build-adaptation-docker.sh
   ```

## Сборка образа

Один раз подготовить определения образов:

```bash
git clone --depth 1 --branch droidian \
    https://github.com/droidian-images/droidian src/droidian-images
(cd src/droidian-images && git submodule update --init --depth 1)
```

Затем:

```bash
./scripts/build-image-docker.sh
```

Скрипт:

1. кладёт `image/community_devices.yml` в клон `droidian-images`;
2. обновляет локальный apt-репозиторий (`src/droidian-images/apt`) нашими
   `.deb` и генерирует `Packages`/`Release` в build-контейнере;
3. запускает `debos` в `quay.io/droidian/rootfs-builder:current-amd64`
   (privileged, нужен LVM/loop).

Результат: `build/images/droidian-UNOFFICIAL-phosh-phone-xiaomi_davinci-api30-arm64-*.zip`.

Переопределяемое:

| Переменная | По умолчанию |
|---|---|
| `DROIDIAN_VERSION` | `101` (стабильный снапшот) |
| `DROIDIAN_ROOTFS_BUILDER` | `quay.io/droidian/rootfs-builder:current-amd64` |
| `DROIDIAN_BUILD_IMAGE` | `quay.io/droidian/build-essential:current-amd64` |
| `DROIDIAN_IMAGES_SRC` | `src/droidian-images` |

## Прошивка

```bash
cd build/images
unzip droidian-UNOFFICIAL-phosh-phone-xiaomi_davinci-api30-arm64-*.zip
cd droidian-UNOFFICIAL-...        # каталог, куда распаковался zip
sudo ./flash_all.sh
```

`flash_all.sh` проверит `fastboot getvar product` по
`FLASH_INFO_DEVICE_IDS = davinci davinciin` и откажется шить чужое
устройство. Пароль по умолчанию — `1234`.

## Проверка после первой загрузки

```bash
adb shell
cat /proc/cmdline            # droidian.lvm.prefer, наш console=
uname -r                     # 4.14-357-xiaomi-davinci
systemctl status lxc@android
lxc-checkconfig
```

Если устройство не доходит до USB-сети, смотреть `docs/debugging.md`
(USB-гаджет, `dmesg` через `console=ttyMSM0`, `pmos_continue_boot` и т.п.).
