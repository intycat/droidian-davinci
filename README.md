# droidian-davinci

Порт **Droidian** для Xiaomi Mi 9T / Redmi K20 (**davinci**, Qualcomm SM7150).

> Статус: **ядро и адаптация собираются, образ собирается**. На устройство
> ничего не прошивалось. Всё, что помечено `TODO` или `verify`, нужно
> подтвердить на железе.

## Выбранная стратегия (вариант B)

| Слой | Решение | Почему |
|---|---|---|
| Halium / API | **Halium 11 / api30** | Последний официальный vendor davinci — Android 11 (MIUI 12.5.2.0 / 12.1.4.0) |
| Ядро | **LineageOS `lineage-23.2`**, kernel 4.14 (`sm6150`) | Самое живое дерево, при этом vendor всё равно остаётся A11 |
| Device tree / блобы | LineageOS davinci + MIUI A11 | Современный bring-up: UDFPS, моторчик камеры, дисплей |
| Адаптация | форк `adaptation-droidian-miatoll` | Ближайший структурный референс (Xiaomi, 4.14, api29) |
| Rootfs | `droidian-...-rootfs-api30-arm64` | Официально поддерживаемый api30 |

Подробнее: [docs/decisions.md](docs/decisions.md).

## Структура репозитория

```
docs/                 решения, инвентаризация устройства, заметки по порту
kernel/overlay/       debian-пакетинг ядра + Droidian config fragments
adaptation/           исходники adaptation-xiaomi-davinci (Debian source package)
image/                community_devices.yml для droidian-images
scripts/              сбор информации, bootstrap ядра, сборка пакетов и образа
src/                  внешние клоны (kernel, droidian-images) — в .gitignore
```

## Быстрый старт

### 0. Требования к хосту

- Linux x86_64, ~40+ ГБ свободного места (полный kernel build заметно больше)
- `git`, `curl`, `python3`, `adb`, `fastboot`
- Docker (образ `quay.io/droidian/build-essential:current-amd64`; можно
  переопределить через `DROIDIAN_BUILD_IMAGE`)
- Пользователь должен иметь доступ к Docker (`docker info` без sudo) **или**
  запускать сборку через `sudo`.

Если `docker info` отвечает `permission denied`:

```bash
sudo usermod -aG docker "$USER"
# перелогиниться, затем:
docker info
```

Проверка:

```bash
./scripts/check-host.sh
```

### 1. Снять информацию с устройства

Телефон сейчас на crDroid. Подключи по USB, включи отладку и выполни:

```bash
./scripts/collect-device-info.sh
```

Результат — в `device-info/`. Главное, что надо проверить:

```bash
grep -E 'ro\.vndk\.version|ro\.vendor\.build\.version\.sdk|ro\.board\.api_level' device-info/props.txt
```

Должно быть **30**. Если нет — стратегию api30 надо пересмотреть.

### 2. Ядро

Клон уже лежит в `src/kernel/xiaomi/sm6150` (lineage-23.2, shallow).
Наложить пакетинг и фрагменты:

```bash
./scripts/bootstrap-kernel.sh
```

Собрать (Docker):

```bash
./scripts/build-kernel-docker.sh
```

Результат — `linux-*.deb` в `build/packages/`.

### 3. Адаптация

```bash
./scripts/build-adaptation-docker.sh
```

Результат — `adaptation-xiaomi-davinci*.deb` в `build/packages/`
(через `dpkg-buildpackage` в официальном контейнере).

### 4. Образ

```bash
./scripts/build-image-docker.sh
```

Fastboot-образ (LVM + rootfs + наша адаптация) в `build/images/`.
Прошивка и требования — [docs/image.md](docs/image.md).

### 5. Сборка в GitHub Actions (если локально долго)

Ядро + адаптация + образ собираются workflow
[`.github/workflows/build.yml`](.github/workflows/build.yml); результат —
артефакт `droidian-image`. Подробности: [docs/ci.md](docs/ci.md).

## Открытые вопросы (проверить на устройстве)

- [x] `ro.vndk.version == 30` — на crDroid пустой (A16 vendor), нужен сток A11
- [x] dynamic partitions: vendor логический (`dm-1`), после стока должен стать физическим
- [ ] автоопределение `userdata` в Halium (резерв: `set-datapart.sh`)
- [ ] путь к davinci DTB/DTBO в kernel-дереве
- [ ] рабочий clang для 4.14-openela из набора Droidian
- [ ] моторчик pop-up камеры: HAL или sysfs
- [ ] UDFPS: реально ли завести под Halium

## Полезные ссылки

- Droidian porting guide: <https://github.com/droidian/porting-guide>
- Droidian devices: <https://devices.droidian.org>
- LineageOS davinci: <https://wiki.lineageos.org/devices/davinci/>
- Kernel: <https://github.com/LineageOS/android_kernel_xiaomi_sm6150>
- Device tree: <https://github.com/LineageOS/android_device_xiaomi_davinci>
- miatoll reference: <https://github.com/droidian-devices/adaptation-droidian-miatoll>
- postmarketOS mainline (для подсматривания железа): <https://wiki.postmarketos.org/wiki/Xiaomi_Mi_9T_/_Redmi_K20_(xiaomi-davinci)>
