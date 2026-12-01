# Kernel overlay

Этот каталог копируется поверх клона
`LineageOS/android_kernel_xiaomi_sm6150` (`lineage-23.2`) скриптом
`scripts/bootstrap-kernel.sh`. Скрипт **удаляет** `debian/` и `droidian/` в
клоне перед копированием, поэтому overlay — единственный источник правды.

## Что менять под davinci

1. **`debian/kernel-info.mk`**
   - `KERNEL_IMAGE_DTB` — `arch/arm64/boot/dts/qcom/xiaomi-sdmmagpie.dtb`
     (общий base DTB, собирается как prerequisite overlay'а).
   - `KERNEL_IMAGE_DTB_OVERLAY` — `.../davinci-sdmmagpie-overlay.dtbo`.
   - `debian/dtbo_config.cfg` — пакует все три overlay'я (`davinci`,
     `davinci_m0a`, `davinci_m0b`) в `dtbo.img`, как в LOS.
   - `datapart=` — `scripts/set-datapart.sh`.
   - `CLANG_VERSION` / `BUILD_PATH` — подобрать рабочий clang (старт: 12.0).
   - `FLASH_INFO_CPU` — сверить с `/proc/cpuinfo` на устройстве.
   - `KERNEL_BOOTIMAGE_CMDLINE` — base из LOS + `console=tty0 datapart=...
     droidian.lvm.prefer`.

2. **`droidian/davinci.config`** — копия LOS
   `arch/arm64/configs/vendor/davinci.config`. При обновлении kernel-ветки
   обновить из дерева.

3. **`droidian/common_fragments/`** — вендоренные фрагменты из
   `droidian-devices/common_fragments`, ветка `4.14-android`:
   `halium.config`, `droidian.config`, `container.config`, `debug.config`.
   Не редактировать вручную без причины; при обновлении upstream
   перекачать.

## Сборка

```bash
./scripts/bootstrap-kernel.sh
./scripts/set-datapart.sh      # телефон подключён
./scripts/build-kernel-docker.sh
```

## Если сборка падает

- **clang**: менять `CLANG_VERSION` (12.0 → 10.0 → 14.0 → 17.0) в
  `kernel-info.mk`. `DEB_TOOLCHAIN` и `BUILD_PATH` подхватят его
  автоматически.
- **DTB/DTBO**: проверить, что `make dtbs` создаёт
  `out/KERNEL_OBJ/arch/arm64/boot/dts/qcom/{xiaomi-sdmmagpie.dtb,davinci-sdmmagpie-overlay.dtbo}`.
  При ошибках dtc в `debian/rules` уже добавлен `DTC_EXT=/usr/bin/dtc`.
- **Halium code patches**: если конфигов мало, искать `halium-11` патчи под
  4.14 и добавлять в kernel source / `debian/initramfs-overlay`.
- **changelog/compat**: их нет намеренно. `releng-build-package` генерирует
  changelog, compat задан через `debhelper-compat (= 13)` в `control`.
