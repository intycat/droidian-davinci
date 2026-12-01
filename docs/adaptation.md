# Adaptation package

`adaptation-xiaomi-davinci` — Debian source package с device-specific
настройками. Он не содержит ядро; ядро приходит отдельным пакетом
`linux-bootimage-xiaomi-davinci`.

Структура близка к
[`adaptation-fxtec-pro1x`](https://github.com/droidian-devices/adaptation-fxtec-pro1x)
(api30, Phosh) и
[`adaptation-droidian-miatoll`](https://github.com/droidian-devices/adaptation-droidian-miatoll)
(Xiaomi, 4.14, но api29/Lomiri).

## Пакеты

| Пакет | Что делает |
|---|---|
| `adaptation-xiaomi-davinci` | метапакет: ядро, api30-база, конфиги |
| `adaptation-xiaomi-davinci-configs` | udev, systemd, скрипты, glib overrides |
| `adaptation-xiaomi-davinci-android` | overlays для Android init (`droid-system-overlay`, `droid-vendor-overlay`); пока заглушка |

Метапакет намеренно лёгкий (как у fxtec pro1x): всё остальное
(Phosh, mobile-settings, ofono, audio) уже тянет rootfs +
`adaptation-hybris-api30-phone`.

## Ключевые файлы

```
adaptation/
├── debian/
│   ├── control
│   ├── rules
│   ├── changelog
│   └── adaptation-xiaomi-davinci-*.install/.dirs
├── etc/
│   ├── udev/rules.d/70-android.rules   # общие Android udev-правила
│   ├── udev/rules.d/90-phoc.rules
│   ├── ofono/binder.d/10-ignore-apn-errors.conf
│   ├── phosh/phoc.ini
│   └── security/limits.d/pulse.conf
├── usr/bin/
│   ├── davinci-preboot.sh
│   ├── davinci-postboot.sh
│   ├── davinci-quirks.sh
│   └── mobile-quirks.sh
├── usr/lib/droidian/device/            # флаги/конфиги Droidian
├── usr/lib/systemd/{system,user}/      # юниты
├── usr/share/glib-2.0/schemas/         # gschema overrides
└── var/lib/droidian/                   # lxc_attach_workaround
```

## Что обязательно проверить/дополнить

- [ ] `davinci-postboot.sh`: путь к Wi-Fi (`/dev/wlan`?), lowmemorykiller
- [ ] `droidian-camera.conf`: blacklist camera ID (сейчас пусто)
- [ ] `phoc.ini`: имя выходного display (`DSI-1` или `HWCOMPOSER-1`) и scale
- [ ] `10_davinci.gschema.override`: кривая автояркости, double-tap
- [ ] `droid-vendor-overlay`: audio policy, init.rc правки, vintf
- [ ] проверить на устройстве, что `lxc_attach_workaround` вообще нужен
- [x] `adaptation-hybris-api30-phone` существует в репозитории Droidian
      (`31+git20260630...`, зависит от ofono-binder-plugin и audio)

## Сборка

```bash
cd adaptation
dpkg-buildpackage -b -uc -us
```

или через Droidian tooling (рекомендуется, сам генерирует changelog/подпись):

```bash
git clone https://github.com/droidian-releng/droidian-build-tools
droidian-build-tools/bin/droidian-build-package
```

Для `droidian-build-package` нужен git-репозиторий и файл
`droidian/device-info` (см. `droidian-new-device`). Пока проще собрать
`dpkg-buildpackage` в Docker-контейнере Droidian.

## Установка для первых тестов

Самый быстрый путь — recovery-zip:

1. Скачать `droidian-OFFICIAL-phosh-phone-rootfs-api30-arm64-*.zip`.
2. Собрать `adaptation-*.deb`.
3. На устройстве:
   ```bash
   package-sideload-create adaptation-xiaomi-davinci.zip \
       adaptation-xiaomi-davinci adaptation-xiaomi-davinci-configs
   ```
4. Из TWRP sideload'ить rootfs, затем adaptation zip.

Для постоянной установки — fastboot-образ через `droidian-images` CI
(см. `rootfs-creation.md` и `host-package-repo.md` в porting guide).

## Референсы

- `droidian-devices/adaptation-fxtec-pro1x` (api30, Phosh)
- `droidian-devices/adaptation-droidian-miatoll` (api29, Xiaomi, 4.14)
- `sony bahamut` (api30, dynamic partitions) — kernel-репо без adaptation
