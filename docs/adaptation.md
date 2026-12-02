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
│   ├── ofono/binder.conf               # оба RIL-слота (DSDS)
│   ├── ofono/main.conf                 # AutoSelectDataSim = always
│   ├── ofono/binder.d/10-ignore-apn-errors.conf
│   ├── phosh/phoc.ini
│   └── security/limits.d/pulse.conf
├── usr/bin/
│   ├── davinci-preboot.sh
│   ├── davinci-postboot.sh
│   ├── davinci-quirks.sh
│   ├── mobile-quirks.sh
│   └── droid/droid-get-bt-address.sh   # MAC без getprop (BT по умолчанию off)
├── usr/lib/droidian/device/            # флаги/конфиги Droidian
├── usr/lib/systemd/{system,user}/      # юниты
│   └── system/bluebinder.service.d/99-davinci.conf  # BT off + Restart=no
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
./scripts/build-adaptation-docker.sh
```

Скрипт собирает source package через `dpkg-buildpackage` в официальном
контейнере `quay.io/droidian/build-essential:current-amd64` и складывает
`.deb` в `build/packages/`.

## Установка для первых тестов

Стандартный путь — fastboot-образ, который собирает
`./scripts/build-image-docker.sh`: адаптация и ядро устанавливаются в rootfs
на этапе сборки, ничего докладывать на устройстве не нужно. Подробности:
[docs/image.md](image.md).

Recovery-zip (TWRP + `package-sideload-create`) остаётся запасным вариантом:
`rootfs.img` там живёт файлом в `/data`, и образ не использует LVM.

## Референсы

- `droidian-devices/adaptation-fxtec-pro1x` (api30, Phosh)
- `droidian-devices/adaptation-droidian-miatoll` (api29, Xiaomi, 4.14)
- `sony bahamut` (api30, dynamic partitions) — kernel-репо без adaptation
